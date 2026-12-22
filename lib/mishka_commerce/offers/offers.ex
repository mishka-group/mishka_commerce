# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers do
  @moduledoc """
  What the rest of Commerce asks about discounts: what a cart costs with them, and the use of them by an order.

  ## The checkout: `price/3`

      {:ok, cart} = Offers.Cart.builder(%{currency: "USD", lines: lines, delivery_minor: 700})

      Offers.price(cart, site_id,
        code: "WELCOME10",
        customer: customer,
        orders_before: 0,
        visitor: visitor_key
      )
      #=> %Offers.Applied{off_minor: 480, parts: [...], why_not: nil}

  It always answers a price: a code that does not count is in `why_not`, with a sentence for the buyer. It writes
  nothing, and asks the plugins (`commerce:discount:before_apply`), so it runs **before** a transaction opens. The
  counting itself is `MishkaCommerce.Offers.Apply.apply/2`, which is pure.

  A customer comes with how many orders they placed, so nobody who knows them forgets to say it.

  ## Who guesses

  A try is counted before the code is looked up, in one step, and given back when the code was right. So many tries at
  once are counted as many.

    * **A visitor** has ten wrong codes in ten minutes. After that their codes are not looked up. `visitor` is a text
      that stays the same for one visitor, such as the session's key. It has to come with a code.
    * **A store** has 200 wrong codes in ten minutes, whoever typed them, since a new cookie is a new visitor. Then it is
      guarded: the code of a stranger is not looked up while they shop, right or wrong, and the answer says that it
      is checked as the order is placed (`:at_order`). `placing: true` is that check. So a guesser pays for each try with
      a whole checkout, and no right code is ever lost to a buyer. Somebody with an account of the store, whose email is
      proven, is no stranger.

  Only the seller's own pages say `visitor: :staff`, who is not counted.

  ## An order: `take/3` and `give_back/2`

  `take/3` writes the uses inside the transaction that places the order, and `give_back/2` inside the one that
  cancels it.

    * It holds the row of the customer, then the row of each discount in the order of their ids, and judges **every rule
      again** for the customer of the order: that it runs, its days, its limits, the least the cart has to be, the
      products, the segment, a first order, once for each buyer, and what goes together. A price made for a guest gives
      a returning customer nothing they may not have.
    * `orders_before` is asked while the customer is held, with every id the person has in the store. Whoever places another
      order of theirs waits, so of two first orders at once one is the first.
    * A limit is never passed and a single code never works twice, however many buy at once.
    * A second `take/3` or `give_back/2` for the same order changes nothing.
    * What it refuses comes back as `{:refuse, sentence}`. The caller rolls back, prices the cart again and shows the
      new total: an order is never placed at a price nobody saw.

  **The place of these locks:** after the cart, the payment attempts, the payment and the order, and before the stock's
  hold and levels: customer, discounts by id, code. A customer is held in a way that does not wait for a row that
  only points at them, so the order may be written first.

  The amount is the `applied` the buyer agreed to, so an edit of a discount's percent counts from the next price. A plugin
  of `before_apply` is asked for the price alone: nobody's code runs while rows are held.

  ## Telemetry

  Counts with the store, and never a code or a buyer:

    * `[:mishka_cms, :commerce_offers, :taken]`: a use, `%{site_id:, kind:}`. It is counted inside the order, which may still be rolled back;
    * `[:mishka_cms, :commerce_offers, :given_back]`: a use given back, `%{site_id:}`;
    * `[:mishka_cms, :commerce_offers, :refused]`: a use refused as the order was placed, `%{site_id:, reason:}`;
    * `[:mishka_cms, :commerce_offers, :wrong_code]`: a code that says nothing, `%{site_id:}`;
    * `[:mishka_cms, :commerce_offers, :slowed_down]`: a code that was not looked up, `%{site_id:, by: :visitor | :store}`;
    * `[:mishka_cms, :commerce_offers, :codes]`: how many codes were made at once, `%{site_id:}`.
  """

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCmsCore.Runtime.States.RateLimitState
  alias MishkaCommerce.{Buyers, Events, Money, PluginRun, Settings}
  alias MishkaCommerce.Buyers.Customer

  alias MishkaCommerce.Offers.{
    Applied,
    Apply,
    Cart,
    Days,
    Discount,
    DiscountCode,
    DiscountUse,
    Facts,
    Helpers,
    Offer,
    Offered,
    WhyNot
  }

  alias MishkaCommerce.Store.Helpers.Rates

  @with_free_delivery "commerce.offers.with_free_delivery"
  @tries 10
  @store_tries 200
  @window :timer.minutes(10)
  @month 30
  @best 6

  @doc "The setting whether a cart with free delivery still takes a code."
  @spec with_free_delivery_key() :: String.t()
  def with_free_delivery_key, do: @with_free_delivery

  @doc """
  The cart with the discounts that count for this buyer now. `opts`:

    * `:code` - what the buyer typed
    * `:customer` - who they are (`MishkaCommerce.Buyers.enter/3`), nil while the shop does not know
    * `:orders_before` - how many orders they have placed; it has to come with a customer
    * `:visitor` - who types the code; it has to come with one, see the moduledoc
    * `:placing` - whether the buyer pressed the button that places the order (false)
  """
  @spec price(Cart.t(), String.t(), keyword()) :: Applied.t()
  def price(%Cart{} = cart, site_id, opts \\ []) do
    customer = opts[:customer]
    before = if customer, do: Keyword.fetch!(opts, :orders_before), else: 0

    {:ok, offered} =
      Offered.builder(%{with_free_delivery: Settings.get(@with_free_delivery, site_id)})

    offered = %{offered | automatic: Facts.automatic(site_id, customer, before)}

    case typed(opts[:code]) do
      nil -> asked(cart, offered, site_id, [])
      code -> tried(cart, offered, code, {site_id, customer, before}, opts)
    end
  end

  @doc """
  The cart with one discount alone, as if the buyer were anybody it is for, for the seller who tries it. The store's other
  automatic discounts count beside it as they would at the checkout.
  """
  @spec try_out(Cart.t(), struct(), String.t() | nil) :: Applied.t()
  def try_out(%Cart{} = cart, %Discount{site_id: site_id} = discount, code \\ nil) do
    others = site_id |> Facts.automatic(nil, 0) |> Enum.reject(&(&1.id == discount.id))
    mine = Facts.of_discount(discount, code)

    {:ok, offered} =
      Offered.builder(%{with_free_delivery: Settings.get(@with_free_delivery, site_id)})

    offered =
      case discount.automatic do
        true -> %{offered | automatic: Enum.reject([mine | others], &is_nil/1)}
        false -> %{offered | automatic: others, code: mine || :unknown}
      end

    applied = asked(cart, offered, site_id, [])

    case mine do
      %Offer{automatic: true} -> %{applied | why_not: Apply.why_not(mine, cart)}
      _by_code_or_off -> applied
    end
  end

  ## The code

  defp typed(nil), do: nil

  defp typed(code) do
    case String.trim(code) do
      "" -> nil
      code -> code
    end
  end

  defp tried(cart, offered, code, {site_id, customer, before}, opts) do
    visitor = Keyword.fetch!(opts, :visitor)
    known? = opts[:placing] == true or match?(%{user_id: id} when is_binary(id), customer)

    case counted(site_id, visitor, known?) do
      :ok ->
        offer = Facts.of_code(code, site_id, customer, before)
        applied = asked(cart, %{offered | code: offer}, site_id, [])
        judged(WhyNot.wrong?(applied.why_not), site_id, visitor)
        applied

      {:not_looked_up, reason, by} ->
        Helpers.count(:slowed_down, site_id, %{by: by})
        asked(cart, %{offered | code: reason}, site_id, [])
    end
  end

  # Counted first, so tries that come at once are each a number of their own.
  defp counted(_site_id, :staff, _known?), do: :ok

  defp counted(site_id, visitor, known?) do
    case RateLimitState.hit(guess(site_id, visitor), @window, @tries) do
      {:deny, _wait} -> {:not_looked_up, :slow_down, :visitor}
      {:allow, _count} -> counted_of_store(site_id, visitor, known?)
    end
  end

  defp counted_of_store(site_id, visitor, known?) do
    case RateLimitState.hit(guess(site_id), @window, @store_tries) do
      {:deny, _wait} when not known? ->
        given_back(site_id, visitor)
        {:not_looked_up, :at_order, :store}

      _allowed_or_known ->
        :ok
    end
  end

  defp judged(true, site_id, _visitor), do: Helpers.count(:wrong_code, site_id)
  defp judged(false, site_id, visitor), do: given_back(site_id, visitor)

  defp given_back(_site_id, :staff), do: :ok

  defp given_back(site_id, visitor) do
    RateLimitState.inc(guess(site_id, visitor), @window, -1)
    RateLimitState.inc(guess(site_id), @window, -1)
    :ok
  end

  defp guess(site_id), do: "commerce_codes:#{site_id}"

  # The visitor's session is not kept as it is, only what it hashes to.
  defp guess(site_id, visitor) when is_binary(visitor),
    do: "commerce_code:#{site_id}:" <> Base.encode16(:crypto.hash(:sha256, visitor))

  ## The plugins' question: each discount that counts is asked about once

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

  defp ask(part, cart, site_id) do
    payload = %{
      discount: %{id: part.discount_id, name: part.name, kind: part.kind},
      cart: cart,
      amount_minor: part.amount_minor
    }

    PluginRun.ask(Events.discount_before_apply(), payload, site_id)
  end

  defp changed(offered, _id, %{amount_minor: same}, {:ok, %{amount_minor: same}}), do: offered

  defp changed(offered, id, _part, {:ok, %{amount_minor: minor}}) when is_integer(minor),
    do: with_offer(offered, id, &%{&1 | fixed_minor: max(minor, 0)})

  defp changed(offered, _id, _part, {:ok, _no_amount}), do: offered

  defp changed(offered, id, _part, {:refuse, sentence}),
    do: with_offer(offered, id, &%{&1 | refusal: sentence})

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
    * `cart` - its lines and its delivery as they are now, the ones that were priced
    * `sales_minor` - what the buyer pays for it in all
    * `orders_before` - given every id the buyer has in the store, how many orders of theirs count as placed, without
      this one. It is asked inside the transaction, while no other order of theirs can be placed.
  """
  @type order :: %{
          required(:id) => String.t(),
          required(:customer) => struct(),
          required(:cart) => Cart.t(),
          required(:sales_minor) => non_neg_integer(),
          required(:orders_before) => ([String.t()] -> non_neg_integer())
        }

  @doc """
  Writes the use of each discount of `applied` by this order, in the caller's transaction, when every rule still holds
  for its customer (see the moduledoc).
  """
  @spec take(Applied.t(), order(), String.t()) :: {:ok, [struct()]} | {:refuse, String.t()}
  def take(%Applied{parts: []}, %{id: _id, customer: %Customer{}, cart: %Cart{}}, _site_id),
    do: {:ok, []}

  def take(%Applied{} = applied, %{customer: %Customer{}, orders_before: count} = order, site_id)
      when is_function(count, 1) do
    in_transaction!()
    customer = held_customer(order.customer, site_id)

    case uses_of(order.id, site_id) do
      [] -> judged_again(applied, %{order | customer: customer}, site_id)
      uses -> {:ok, uses}
    end
  end

  defp judged_again(applied, %{cart: cart, customer: customer} = order, site_id) do
    before = order.orders_before.(Buyers.ids(customer))
    parts = Enum.sort_by(applied.parts, & &1.discount_id)

    with :ok <- same_cart(applied, cart),
         {:ok, held} <- held(parts, customer, before, site_id),
         :ok <- still_holds(held, cart, site_id),
         :ok <- codes_left(parts, site_id) do
      {:ok,
       Enum.map(held, fn {part, discount, _offer} -> write(part, applied, order, discount) end)}
    else
      {:refused, offer, why_not} -> refused(offer, why_not, site_id)
    end
  end

  # As they are now, and who they were merged into meanwhile. A row that points at them does not have to wait.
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

  defp same_cart(applied, cart) do
    lines = Enum.sort(Enum.map(cart.lines, & &1.id))
    now = {cart.currency, Cart.items(cart), lines}

    case {applied.currency, applied.items_minor, Enum.sort(Map.keys(applied.lines))} do
      ^now -> :ok
      _another -> {:refused, nil, WhyNot.new(:cart_changed)}
    end
  end

  # Each discount as it is now, judged for this buyer, and held until the transaction ends.
  defp held(parts, customer, before, site_id) do
    Enum.reduce_while(parts, {:ok, []}, fn part, {:ok, held} ->
      with {:ok, %{removed_at: nil} = discount} <- Helpers.lock(part.discount_id, site_id),
           %Offer{automatic: way} = offer when way == part.automatic <-
             Facts.of_order(discount, part.code_id, customer, before) do
        {:cont, {:ok, held ++ [{part, discount, offer}]}}
      else
        _gone -> {:halt, {:refused, part, WhyNot.new(:unknown)}}
      end
    end)
  end

  defp still_holds(held, cart, site_id) do
    held
    |> Enum.map(fn {_part, _discount, offer} -> offer end)
    |> Apply.holds(cart, Settings.get(@with_free_delivery, site_id))
  end

  defp codes_left(parts, site_id) do
    Enum.find_value(parts, :ok, fn
      %{code_id: nil} ->
        nil

      %{code_id: id} = part ->
        if count_code(id, 1, site_id) == [],
          do: {:refused, part, WhyNot.new(:code_used)}
    end)
  end

  # One update, that finds no row when the code is gone or its limit is reached.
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

  # Its row is held by now, so the number is added to what is there.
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
          currency: applied.currency,
          amount_minor: part.amount_minor,
          delivery_minor: part.delivery_minor,
          sales_minor: order.sales_minor,
          day: Days.today(site_id)
        },
        tenant: site_id,
        authorize?: false
      )
      |> Ash.create!()

    Helpers.count(:taken, site_id, %{kind: discount.kind})
    use
  end

  # "This code" are no words for a discount that came by itself: the buyer knows that one by its name.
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

  # The discount first, as `take/3` does; then the use as it is by now.
  defp returned?(%{id: id, discount_id: discount_id, code_id: code_id, site_id: site_id}) do
    {:ok, discount} = Helpers.lock(discount_id, site_id)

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
    case Ash.DataLayer.in_transaction?(DiscountUse) do
      true ->
        :ok

      false ->
        raise ArgumentError,
              "a discount is taken and given back inside the transaction of its order, so both happen or neither"
    end
  end

  ## The numbers of the pages

  @doc """
  The numbers above the discounts, of the store `actor` looks at or, for a master on All stores, of every store: how
  many there are by state, and for the last 30 days the uses, the orders, what those came to and what was given away.
  Money is in the store's currency, or in US dollars at today's rate over several stores.
  """
  @spec numbers(map()) :: map()
  def numbers(actor) do
    uses = month(actor)
    currency = currency(actor)

    %{
      states: states(actor),
      together: together(actor),
      uses: length(uses),
      orders: uses |> Enum.uniq_by(& &1.order_id) |> length(),
      sales: uses |> Enum.uniq_by(& &1.order_id) |> summed(& &1.sales_minor, currency),
      given: summed(uses, &given/1, currency),
      best: best(uses, currency, actor)
    }
  end

  defp given(use), do: use.amount_minor + use.delivery_minor

  # The six that brought the most, in the currency of the page.
  defp best(uses, currency, actor) do
    rows =
      uses
      |> Enum.group_by(& &1.discount_id)
      |> Enum.map(fn {id, uses} ->
        %{
          id: id,
          sales: summed(uses, & &1.sales_minor, currency).minor,
          given: summed(uses, &given/1, currency).minor
        }
      end)
      |> Enum.sort_by(& &1.sales, :desc)
      |> Enum.take(@best)

    ids = Enum.map(rows, & &1.id)

    discounts =
      Discount
      |> Ash.Query.for_read(read_action(actor, :master_list, :list), %{}, as(actor))
      |> Ash.Query.filter(id in ^ids)
      |> Ash.Query.load(:code)
      |> Ash.read!()
      |> Map.new(&{&1.id, &1})

    for %{id: id} = row <- rows, discount = discounts[id], do: Map.put(row, :discount, discount)
  end

  defp read_action(%{site_id: nil}, all, _own), do: all
  defp read_action(_actor, _all, own), do: own

  defp states(actor) do
    query =
      Ash.Query.for_read(Discount, read_action(actor, :master_list, :list), %{}, as(actor))

    counts =
      for state <- [:draft, :on, :off, :scheduled, :used_up, :ended],
          do: {state, :count, query: Ash.Query.filter(Discount, state == ^state)}

    Ash.aggregate!(query, counts)
  end

  defp together(actor) do
    query =
      Ash.Query.for_read(Discount, read_action(actor, :master_list, :list), %{}, as(actor))

    counts =
      for way <- [:none, :delivery, :any],
          do: {way, :count, query: Ash.Query.filter(Discount, together == ^way)}

    Ash.aggregate!(query, counts)
  end

  defp month(actor) do
    DiscountUse
    |> Ash.Query.for_read(read_action(actor, :master_read, :read), %{}, as(actor))
    |> Ash.Query.filter(is_nil(returned_at) and inserted_at >= ago(^@month, :day))
    |> Ash.Query.select([
      :order_id,
      :discount_id,
      :currency,
      :sales_minor,
      :amount_minor,
      :delivery_minor,
      :site_id
    ])
    |> Ash.read!()
  end

  defp as(%{site_id: site_id} = actor), do: [actor: actor, tenant: site_id]

  @doc "The currency the numbers of `actor` are in."
  @spec currency(map()) :: String.t()
  def currency(%{site_id: nil}), do: "USD"

  def currency(%{site_id: site_id}),
    do: MishkaCommerce.public_store_profile!(tenant: site_id, authorize?: false).currency

  defp summed(uses, amount, currency) do
    uses
    |> Enum.group_by(&{&1.site_id, &1.currency}, amount)
    |> Enum.map(fn {{site_id, from}, minors} ->
      shown(Enum.sum(minors), from, currency, site_id)
    end)
    |> Enum.sum()
    |> money(currency)
  end

  @doc """
  `minor` of `from` in `currency`, at the store's rate of today, in its smallest unit. Nothing when nobody has given a
  rate.
  """
  @spec shown(integer(), String.t(), String.t(), String.t()) :: integer()
  def shown(minor, same, same, _site_id), do: minor

  def shown(minor, from, currency, site_id) do
    with %{} = rates <- Rates.of(site_id),
         {:ok, money} <- Rates.convert(rates, money(minor, from), currency) do
      money.minor
    else
      _no_rate -> 0
    end
  end

  defp money(minor, currency) do
    {:ok, money} = Money.new(minor, currency)
    money
  end

  @doc """
  The uses of one discount for each of the last 30 days, today last: `[{~D[2026-12-22], 3}, ...]`. A day is the store's.
  """
  @spec by_day(struct(), keyword()) :: [{Date.t(), non_neg_integer()}]
  def by_day(%Discount{id: id, site_id: site_id}, opts) do
    today = Days.today(site_id)
    first = Date.add(today, 1 - @month)

    counts =
      DiscountUse
      |> Ash.Query.for_read(:of_discount, %{discount_id: id}, [tenant: site_id] ++ opts)
      |> Ash.Query.filter(day >= ^first)
      |> Ash.Query.select([:day])
      |> Ash.read!()
      |> Enum.frequencies_by(& &1.day)

    for day <- Date.range(first, today), do: {day, Map.get(counts, day, 0)}
  end
end
