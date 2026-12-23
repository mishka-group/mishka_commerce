# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers do
  @moduledoc """
  What the rest of Commerce asks about discounts: what a cart costs with them, and the use of them by an order.

  ## The checkout: `price/3`

      {:ok, cart} = Offers.Cart.builder(%{currency: "USD", lines: lines, delivery: Amount.of("USD", 7)})

      Offers.price(cart, site_id,
        code: "WELCOME10",
        customer: customer,
        orders_before: 0,
        visitor: visitor_key,
        address: socket.assigns.client_request.remote_ip
      )
      #=> %Offers.Applied{off: Money.new(:USD, "4.80"), parts: [...], why_not: nil}

  It always answers a price: a code that does not count is in `why_not`, with a sentence for the buyer. It writes
  nothing, and asks the plugins (`commerce:discount:before_apply`), so it runs **before** a transaction opens. The
  counting itself is `MishkaCommerce.Offers.Apply.apply/2`, which is pure.

  A line needs its `product_id` alone: the collections it is in, by hand or by a rule, are read here as they are now
  (`MishkaCommerce.Catalogue.Collections.ids_of/2`), and again as the order is placed.

  A customer comes with how many orders they placed, so nobody who knows them forgets to say it.

  The answer remembers its cart, and what the discounts come to without the plugins, so that `take/3` can compare.
  The id of a code is in it only once the code is known to be one, and never beside the answer to a wrong one.

  ## Who guesses

  Wrong codes are counted for a visitor, an account and a network, and never against anybody else
  (`MishkaCommerce.Offers.Guesses`). What the caller says of who types is a proof and no claim:

    * `visitor` and `address` come with every code, so nobody forgets them;
    * somebody is known by their account only when `user`, the person of this session, is the account of `customer`. A
      customer who was found by an email somebody typed proves nothing;
    * no option switches a limit off. Only the seller's own pages say `visitor: :staff`, who is not counted.

  A code that was right once is no guess any more: the cart keeps the `code_id` of the answer and prices with it. An id
  is looked up without a limit, since nobody guesses one.

  ## An order: `take/3` and `give_back/2`

  `take/3` writes the uses inside the transaction that places the order, and `give_back/2` inside the one that
  cancels it.

    * It holds the row of the customer, then the row of each discount in the order of their ids, and judges **every rule
      again** for the customer of the order: that it runs, its days, its limits, the segment, a first order, once for
      each buyer. A price made for a guest gives a returning customer nothing they may not have.
    * Once for each buyer is once for a customer who is named, and once for an email that is only typed. So nobody uses up the
      code of somebody else by typing their email.
    * Then it **works the whole price out again**, from those rows and the order's own cart, and compares the answer with
      the one the buyer saw. Whatever is different, a line, a rule or a switch of the store, the order is not placed.
    * `orders_before` is asked while the customer is held, with every id the person has in the store. Whoever places another
      order of theirs waits, so of two first orders at once one is the first.
    * A limit is never passed and a single code never works twice, however many buy at once.
    * A second `take/3` or `give_back/2` for the same order changes nothing.
    * What it refuses comes back as `{:refuse, sentence}`. The caller rolls back, prices the cart again and shows the
      new total: an order is never placed at a price nobody saw.
    * The names of the discounts are not compared, so one that was renamed costs the same.
    * `give_back/2` holds the discount first too, and then reads the use as it is by then.

  **The place of these locks:** after the cart, the payment attempts, the payment and the order, and before the stock's
  hold and levels: customer, discounts by id, code. A customer is held in a way that does not wait for a row that
  only points at them, so the order may be written first.

  A plugin of `before_apply` is asked for the price alone, so nobody's question waits while rows are held. Its answer
  stands for the cart it was given and for what the discount took off then: with either changed it counts for nothing.

  ## Telemetry

  Counts with the store, and never a code or a buyer:

    * `[:mishka_cms, :commerce_offers, :taken]`: a use, `%{site_id:, kind:}`. It is counted inside the order, which may still be rolled back;
    * `[:mishka_cms, :commerce_offers, :given_back]`: a use given back, `%{site_id:}`;
    * `[:mishka_cms, :commerce_offers, :refused]`: a use refused as the order was placed, `%{site_id:, reason:}`;
    * `[:mishka_cms, :commerce_offers, :wrong_code]`: a code that says nothing, `%{site_id:}`;
    * `[:mishka_cms, :commerce_offers, :slowed_down]`: a code that was not looked up, `%{site_id:, by: :visitor | :account | :network}`;
    * `[:mishka_cms, :commerce_offers, :many_tries]`: a store had 200 wrong tries in ten minutes, `%{site_id:}`, once for them;
    * `[:mishka_cms, :commerce_offers, :codes]`: how many codes one batch made, `%{site_id:}`.
  """

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.{Amount, Buyers, Events, PluginRun, Settings}
  alias MishkaCommerce.Buyers.Customer
  alias MishkaCommerce.Helpers.{Shapes, TimeZones}
  alias MishkaCommerce.Money, as: Old

  alias MishkaCommerce.Offers.{
    Applied,
    Apply,
    Cart,
    Discount,
    DiscountCode,
    DiscountUse,
    Facts,
    Guesses,
    Helpers,
    Offer,
    Offered,
    WhyNot
  }

  @with_free_delivery "commerce.offers.with_free_delivery"
  @shown_only [:why_not, :code_id, :cart, :plain]

  @doc "The setting whether a cart with free delivery still takes a code."
  @spec with_free_delivery_key() :: String.t()
  def with_free_delivery_key, do: @with_free_delivery

  @doc """
  The cart with the discounts that count for this buyer now. `opts`:

    * `:code` - what the buyer typed
    * `:customer` - who they are (`MishkaCommerce.Buyers.enter/3`), nil while the shop does not know
    * `:orders_before` - how many orders they have placed; it has to come with a customer
    * `:visitor` - who types the code: a text that stays the same for one visitor, such as the session's key. It has to
      come with one
    * `:address` - the client's address as the CMS reads it behind its proxies (`client_request.remote_ip`), never a
      header; nil when there is none. It has to come with a code too
    * `:user` - the person who is signed in **in this session**, never one that was looked up by what was typed
    * `:named` - true when a person of the store picked the customer. A `user` who is the account of `customer` says it too. It decides
      which uses count against "once for each buyer", and has to be what `take/3` is told
    * `:code_id` - in place of a code: the `code_id` of an answer before, as the cart's own row keeps it
  """
  @spec price(Cart.t(), String.t(), keyword()) :: Applied.t()
  def price(%Cart{} = cart, site_id, opts \\ []) do
    cart = Facts.gathered(cart, site_id)
    customer = opts[:customer]
    before = if customer, do: Keyword.fetch!(opts, :orders_before), else: 0

    {:ok, offered} =
      Offered.builder(%{with_free_delivery: Settings.get(@with_free_delivery, site_id)})

    buyer = {site_id, customer, before, named?(customer, opts)}
    offered = %{offered | automatic: Facts.automatic(buyer)}

    case {typed(opts[:code]), opts[:code_id]} do
      {nil, nil} -> asked(cart, offered, site_id)
      {nil, code_id} -> with_code(cart, offered, Facts.of_kept(code_id, buyer), site_id)
      {code, _kept} -> tried(cart, offered, code, buyer, opts)
    end
  end

  @doc """
  The cart with one discount alone, as if the buyer were anybody it is for, for the seller who tries it. The store's other
  automatic discounts count beside it as they would at the checkout.
  """
  @spec try_out(Cart.t(), struct(), String.t() | nil) :: Applied.t()
  def try_out(%Cart{} = cart, %Discount{site_id: site_id} = discount, code \\ nil) do
    cart = Facts.gathered(cart, site_id)
    others = {site_id, nil, 0, false} |> Facts.automatic() |> Enum.reject(&(&1.id == discount.id))
    mine = Facts.of_discount(discount, code)

    {:ok, offered} =
      Offered.builder(%{with_free_delivery: Settings.get(@with_free_delivery, site_id)})

    applied = asked(cart, beside(discount, mine, %{offered | automatic: others}), site_id)

    case mine do
      %Offer{automatic: true} -> %{applied | why_not: Apply.why_not(mine, cart)}
      _by_code_or_off -> applied
    end
  end

  defp beside(%{automatic: false}, mine, offered), do: %{offered | code: mine || :unknown}
  defp beside(_automatic, nil, offered), do: offered

  defp beside(_automatic, mine, %{automatic: others} = offered),
    do: %{offered | automatic: [mine | others]}

  @doc """
  What of a saved discount is deleted: `what?` when every product and collection it was for is, `who?` when its segment is. It
  gives nothing then, and is not for everything.
  """
  @spec lost(struct()) :: %{what?: boolean(), who?: boolean()}
  def lost(%Discount{product_ids: [], collection_ids: [], segment_id: nil}),
    do: %{what?: false, who?: false}

  def lost(%Discount{site_id: site_id} = discount) do
    lost = [:for_nothing, :for_nobody]
    now = Ash.load!(discount, lost, tenant: site_id, authorize?: false, reuse_values?: false)
    %{what?: now.for_nothing, who?: now.for_nobody}
  end

  @doc "The ids of the store's discounts that are for this product or this collection, for a page that hears it changed."
  @spec naming(String.t(), String.t()) :: [String.t()]
  def naming(id, site_id) do
    Discount
    |> Ash.Query.for_read(:list, %{}, tenant: site_id, authorize?: false)
    |> Ash.Query.filter(^id in product_ids or ^id in collection_ids)
    |> Ash.Query.select([:id])
    |> Ash.read!()
    |> Enum.map(& &1.id)
  end

  @doc """
  How many discounts of the store would give nothing without this product or this collection: the question before it is
  deleted says so. One that is over is not counted.
  """
  @spec only_for(struct()) :: non_neg_integer()
  def only_for(%{id: id, site_id: site_id}) do
    Discount
    |> Ash.Query.for_read(:list, %{}, tenant: site_id, authorize?: false)
    |> Ash.Query.filter(only_for(id: ^id) and state not in [:ended, :used_up])
    |> Ash.count!()
  end

  ## The code

  defp typed(nil), do: nil

  defp typed(code) do
    case String.trim(code) do
      "" -> nil
      code -> code
    end
  end

  defp tried(cart, offered, code, {site_id, customer, _before, _named} = buyer, opts) do
    limits = Guesses.limits(site_id, who(customer, opts))

    case Guesses.count(limits) do
      :ok ->
        applied = with_code(cart, offered, Facts.of_code(code, buyer), site_id)

        if WhyNot.wrong?(applied.why_not),
          do: wrong(site_id, limits),
          else: Guesses.give_back(limits)

        applied

      {:too_many, whose} ->
        Helpers.count(:slowed_down, site_id, %{by: whose})
        Guesses.watch(site_id)
        asked(cart, %{offered | code: :slow_down}, site_id)
    end
  end

  defp wrong(_site_id, []), do: :ok

  defp wrong(site_id, _counted) do
    Helpers.count(:wrong_code, site_id)
    Guesses.watch(site_id)
  end

  defp who(customer, opts) do
    %{
      visitor: Keyword.fetch!(opts, :visitor),
      address: Keyword.fetch!(opts, :address),
      account: account(customer, opts[:user])
    }
  end

  defp account(%{user_id: id}, %{id: id}) when is_binary(id), do: id
  defp account(_customer, _stranger), do: nil

  defp named?(customer, opts),
    do: opts[:named] == true or account(customer, opts[:user]) != nil

  defp with_code(cart, offered, offer, site_id) do
    applied = asked(cart, %{offered | code: offer}, site_id)

    case {offer, WhyNot.wrong?(applied.why_not)} do
      {%Offer{code_id: id}, false} -> %{applied | code_id: id}
      _wrong -> applied
    end
  end

  ## The plugins' question: each discount that counts is asked about once

  defp asked(cart, offered, site_id) do
    applied = asked(cart, offered, site_id, [])
    %{applied | cart: cart, plain: Apply.apply(cart, counting(offered, applied))}
  end

  defp asked(cart, offered, site_id, done) do
    applied = Apply.apply(cart, offered)

    case Enum.find(applied.parts, &(&1.discount_id not in done)) do
      nil ->
        applied

      %{discount_id: id} = part ->
        answer = ask(part, cart, site_id)
        asked(cart, changed(offered, id, part, answer), site_id, [id | done])
    end
  end

  defp counting(%Offered{automatic: automatic, code: code} = offered, %{parts: parts}) do
    ids = Enum.map(parts, & &1.discount_id)
    counts = for %Offer{id: id} = offer <- [code | automatic], id in ids, do: offer
    offered(offered, Enum.map(counts, &%{&1 | fixed: nil}))
  end

  defp offered(%Offered{} = offered, offers) do
    {automatic, typed} = Enum.split_with(offers, & &1.automatic)
    %{offered | automatic: automatic, code: List.first(typed)}
  end

  defp ask(part, cart, site_id) do
    payload = %{
      discount: %{id: part.discount_id, name: part.name, kind: part.kind},
      cart: cart,
      amount: part.amount
    }

    PluginRun.ask(Events.discount_before_apply(), payload, site_id)
  end

  defp changed(offered, id, %{amount: was}, {:ok, answer}) do
    case Amount.held(Map.get(answer, :amount)) do
      %Money{currency: currency} = now when currency == was.currency ->
        if Amount.same?(was, now),
          do: offered,
          else: with_offer(offered, id, &%{&1 | fixed: not_below_zero(now)})

      _no_amount_of_the_cart ->
        offered
    end
  end

  defp changed(offered, id, _part, {:refuse, sentence}),
    do: with_offer(offered, id, &%{&1 | refusal: sentence})

  defp not_below_zero(amount), do: Enum.max([amount, Money.zero(amount)], Amount)

  defp with_offer(%Offered{automatic: automatic, code: code} = offered, id, fun) do
    of = fn
      %Offer{id: ^id} = offer -> fun.(offer)
      other -> other
    end

    %{offered | automatic: Enum.map(automatic, of), code: of.(code)}
  end

  ## An order

  @typedoc """
  What `take/3` needs of the order that is being placed:

    * `customer` - whose order it is (`MishkaCommerce.Buyers.enter/3` with the email of the order)
    * `named` - whether the shop knows that it is them: the account that is signed in, or the one a person of the store picked. False for
      a customer who was found by an email somebody typed
    * `cart` - its lines and its delivery as the order writes them, read from the shop's own rows in this transaction
    * `sales_minor` - what the buyer pays for it in all
    * `orders_before` - given every id the buyer has in the store, how many orders of theirs count as placed, without
      this one. It is asked inside the transaction, while no other order of theirs can be placed.
  """
  @type order :: %{
          required(:id) => String.t(),
          required(:customer) => struct(),
          required(:named) => boolean(),
          required(:cart) => Cart.t(),
          required(:sales_minor) => non_neg_integer(),
          required(:orders_before) => ([String.t()] -> non_neg_integer())
        }

  @doc """
  Writes the use of each discount of `applied` by this order, in the caller's transaction, when every rule still holds
  for its customer (see the moduledoc).
  """
  @spec take(Applied.t(), order(), String.t()) :: {:ok, [struct()]} | {:refuse, String.t()}
  def take(%Applied{parts: []} = applied, %{customer: %Customer{}, cart: %Cart{} = cart}, site_id) do
    case same_price(applied, [], Facts.gathered(cart, site_id), site_id) do
      :ok -> {:ok, []}
      {:refused, offer, why_not} -> refused(offer, why_not, site_id)
    end
  end

  def take(%Applied{} = applied, %{customer: %Customer{}, orders_before: count} = order, site_id)
      when is_function(count, 1) do
    in_transaction!()
    customer = held_customer(order.customer, site_id)

    case uses_of(order.id, site_id) do
      [] -> judged_again(applied, gathered(order, customer, site_id), site_id)
      uses -> {:ok, uses}
    end
  end

  defp gathered(%{cart: cart} = order, customer, site_id),
    do: %{order | customer: customer, cart: Facts.gathered(cart, site_id)}

  defp judged_again(applied, %{cart: cart, customer: customer} = order, site_id) do
    before = order.orders_before.(Buyers.ids(customer))
    parts = Enum.sort_by(applied.parts, & &1.discount_id)

    with :ok <- one_currency(applied, cart),
         {:ok, held} <- held(parts, {site_id, customer, before, order.named}),
         offers = Enum.map(held, fn {_part, _discount, offer} -> offer end),
         :ok <- each_counts(offers, cart),
         :ok <- same_price(applied, offers, cart, site_id),
         :ok <- codes_left(parts, site_id) do
      uses =
        Enum.map(held, fn {part, discount, _offer} -> write(part, applied, order, discount) end)

      {:ok, uses}
    else
      {:refused, offer, why_not} -> refused(offer, why_not, site_id)
    end
  end

  defp one_currency(%{currency: currency}, %{currency: currency}), do: :ok
  defp one_currency(_seen, _another), do: {:refused, nil, WhyNot.new(:price_changed)}

  defp held_customer(%{id: id}, site_id) do
    Customer
    |> Ash.Query.filter(id == ^id)
    |> Ash.Query.lock("FOR NO KEY UPDATE")
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> case do
      %{merged_into_id: nil} = customer -> customer
      %{merged_into_id: kept} -> held_customer(%{id: kept}, site_id)
    end
  end

  defp uses_of(order_id, site_id) do
    DiscountUse
    |> Ash.Query.filter(order_id == ^order_id)
    |> Ash.Query.sort(:discount_id)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  defp each_counts(offers, cart) do
    Enum.find_value(offers, :ok, fn offer ->
      why_not = Apply.why_not(offer, cart)
      why_not && {:refused, offer, why_not}
    end)
  end

  defp same_price(applied, offers, cart, site_id) do
    {:ok, offered} =
      Offered.builder(%{with_free_delivery: Settings.get(@with_free_delivery, site_id)})

    fixed = Map.new(applied.parts, &{&1.discount_id, &1.fixed})
    plain = Apply.apply(cart, offered(offered, offers))

    asked = Enum.map(offers, &%{&1 | fixed: fixed[&1.id]})
    now = Apply.apply(cart, offered(offered, asked))
    seen = [Cart.sorted(applied.cart), price_of(applied.plain), price_of(applied)]

    if Shapes.to_data(seen) == Shapes.to_data([Cart.sorted(cart), price_of(plain), price_of(now)]),
      do: :ok,
      else: {:refused, nil, WhyNot.new(:price_changed)}
  end

  defp price_of(%Applied{parts: parts} = applied) do
    parts = parts |> Enum.map(&Map.delete(&1, :name)) |> Enum.sort_by(& &1.discount_id)
    applied |> Map.drop(@shown_only) |> Map.put(:parts, parts)
  end

  defp held(parts, {site_id, _customer, _before, _named} = buyer) do
    Enum.reduce_while(parts, {:ok, []}, fn part, {:ok, held} ->
      with {:ok, %{removed_at: nil} = discount} <- now(part.discount_id, site_id),
           %Offer{automatic: way} = offer when way == part.automatic <-
             Facts.of_order(discount, part.code_id, buyer) do
        {:cont, {:ok, held ++ [{part, discount, offer}]}}
      else
        _gone -> {:halt, {:refused, part, WhyNot.new(:unknown)}}
      end
    end)
  end

  defp now(discount_id, site_id),
    do: MishkaCommerce.system_lock_discount(discount_id, tenant: site_id, authorize?: false)

  defp codes_left(parts, site_id) do
    Enum.find_value(parts, :ok, fn
      %{code_id: nil} ->
        nil

      %{code_id: id} = part ->
        if count_code(id, 1, site_id) == [],
          do: {:refused, part, WhyNot.new(:code_used)}
    end)
  end

  defp count_code(code_id, by, site_id) do
    %{status: :success, records: records} =
      DiscountCode
      |> Ash.Query.filter(id == ^code_id)
      |> usable(by)
      |> Ash.bulk_update(:system_count, %{by: by},
        tenant: site_id,
        authorize?: false,
        return_records?: true,
        return_errors?: true,
        strategy: [:atomic]
      )

    records
  end

  defp usable(query, 1),
    do: Ash.Query.filter(query, is_nil(retired_at) and (is_nil(limit) or uses_count < limit))

  defp usable(query, -1), do: query

  defp count_use(%{site_id: site_id} = discount, by) do
    discount
    |> Changeset.for_update(:system_count, %{by: by}, tenant: site_id, authorize?: false)
    |> Ash.update!()
  end

  defp write(part, applied, order, %{site_id: site_id} = discount) do
    count_use(discount, 1)

    use =
      DiscountUse
      |> Changeset.for_create(
        :system_write,
        %{
          order_id: order.id,
          discount_id: discount.id,
          code_id: part.code_id,
          customer_id: order.customer.id,
          named: order.named,
          currency: applied.currency,
          amount: part.amount,
          delivery: part.delivery,
          sales: Old.at(order.sales_minor, applied.currency),
          day: TimeZones.today(site_id)
        },
        tenant: site_id,
        authorize?: false
      )
      |> Ash.create!()

    Helpers.count(:taken, site_id, %{kind: discount.kind})
    use
  end

  defp refused(offer, %WhyNot{reason: reason} = why_not, site_id) do
    Helpers.count(:refused, site_id, %{reason: reason})

    case offer do
      %{automatic: true} -> {:refuse, WhyNot.new(:no_longer, offer).sentence}
      _by_code -> {:refuse, why_not.sentence}
    end
  end

  @doc """
  Gives back every use of a cancelled order, in the caller's transaction: the buyer, the code and the limit have it
  again. How many were given back; 0 the second time.
  """
  @spec give_back(String.t(), String.t()) :: {:ok, non_neg_integer()}
  def give_back(order_id, site_id) when is_binary(order_id) do
    in_transaction!()

    given =
      DiscountUse
      |> Ash.Query.filter(order_id == ^order_id and is_nil(returned_at))
      |> Ash.Query.sort(:discount_id)
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> Enum.count(&returned?/1)

    {:ok, given}
  end

  defp returned?(%{id: id, discount_id: discount_id, code_id: code_id, site_id: site_id}) do
    {:ok, discount} = now(discount_id, site_id)

    one = Ash.Query.filter(DiscountUse, id == ^id and is_nil(returned_at))

    %{status: :success, records: records} =
      Ash.bulk_update(one, :system_return, %{},
        tenant: site_id,
        authorize?: false,
        return_records?: true,
        return_errors?: true,
        strategy: [:atomic, :stream]
      )

    if records != [] do
      count_use(discount, -1)
      if code_id, do: count_code(code_id, -1, site_id)
      Helpers.count(:given_back, site_id)
    end

    records != []
  end

  defp in_transaction! do
    if !Ash.DataLayer.in_transaction?(DiscountUse) do
      raise ArgumentError,
            "a discount is taken and given back inside the transaction of its order, so both happen or neither"
    end
  end
end
