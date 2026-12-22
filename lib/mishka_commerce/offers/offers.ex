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

  `visitor` is a text that stays the same for one visitor, such as the session's key with their address. After
  ten wrong codes in ten minutes that visitor's codes are not looked up any more. Without a
  visitor nothing is limited, so only the seller's own pages leave it out.

  ## An order: `take/3` and `give_back/2`

  `take/3` writes the uses inside the transaction that places the order, and `give_back/2` inside the one that
  cancels it.

    * It holds the row of each discount, in the order of their ids, then the row of the code, and judges again what
      may have changed since the price: that it runs, its limit, the code's, and once for each buyer. So a
      limit is never passed and a single code never works twice, however many buy at once.
    * A second `take/3` or `give_back/2` for the same order changes nothing.
    * What it refuses comes back as `{:refuse, sentence}`: the caller rolls back and prices the cart again.

  **The place of these locks:** after the cart, the payment attempts, the payment, the order and the customer, and
  before the stock levels. Whoever takes one of those first and then calls here never waits in a ring.

  What was taken off is the `applied` the buyer agreed to. An edit of the discount counts from the next cart.

  ## Telemetry

  Counts with the store, and never a code or a buyer:

    * `[:mishka_cms, :commerce_offers, :taken]`: a use, `%{site_id:, kind:}`. It is counted inside the order, which may still be rolled back;
    * `[:mishka_cms, :commerce_offers, :given_back]`: a use given back, `%{site_id:}`;
    * `[:mishka_cms, :commerce_offers, :refused]`: a use refused as the order was placed, `%{site_id:, reason:}`;
    * `[:mishka_cms, :commerce_offers, :wrong_code]`: a code that says nothing, `%{site_id:}`;
    * `[:mishka_cms, :commerce_offers, :slowed_down]`: a visitor who guesses, `%{site_id:}`;
    * `[:mishka_cms, :commerce_offers, :codes]`: how many codes were made at once, `%{site_id:}`.
  """

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCmsCore.Runtime.States.RateLimitState
  alias MishkaCommerce.Buyers.Customer
  alias MishkaCommerce.{Events, Money, PluginRun, Settings}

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
  @window :timer.minutes(10)
  @month 30

  @doc "The setting whether a cart with free delivery still takes a code."
  @spec with_free_delivery_key() :: String.t()
  def with_free_delivery_key, do: @with_free_delivery

  @doc """
  The cart with the discounts that count for this buyer now. `opts`:

    * `:code` - what the buyer typed
    * `:customer` - who they are (`MishkaCommerce.Buyers.enter/3`), nil while the shop does not know
    * `:orders_before` - how many orders they have placed (0)
    * `:visitor` - who guesses, see the moduledoc
  """
  @spec price(Cart.t(), String.t(), keyword()) :: Applied.t()
  def price(%Cart{} = cart, site_id, opts \\ []) do
    customer = opts[:customer]
    before = opts[:orders_before] || 0

    {:ok, offered} =
      Offered.builder(%{with_free_delivery: Settings.get(@with_free_delivery, site_id)})

    offered = %{
      offered
      | automatic: Facts.automatic(site_id, customer, before),
        code: typed(opts[:code], site_id, customer, before, opts[:visitor])
    }

    applied = asked(cart, offered, site_id, [])
    guessed(applied.why_not, site_id, opts[:visitor])
    applied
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

    asked(cart, offered, site_id, [])
  end

  ## The code

  defp typed(nil, _site_id, _customer, _before, _visitor), do: nil

  defp typed(code, site_id, customer, before, visitor) do
    case String.trim(code) do
      "" -> nil
      code -> looked_up(slowed?(site_id, visitor), code, site_id, customer, before)
    end
  end

  defp looked_up(true, _code, site_id, _customer, _before) do
    Helpers.count(:slowed_down, site_id)
    :slow_down
  end

  defp looked_up(false, code, site_id, customer, before),
    do: Facts.of_code(code, site_id, customer, before)

  defp slowed?(_site_id, nil), do: false

  defp slowed?(site_id, visitor),
    do: RateLimitState.get(guess(site_id, visitor), @window) >= @tries

  defp guessed(why_not, site_id, visitor) do
    if WhyNot.wrong?(why_not) do
      Helpers.count(:wrong_code, site_id)
      if visitor, do: RateLimitState.inc(guess(site_id, visitor), @window)
    end

    :ok
  end

  # The visitor's address or session is not kept as it is, only what it hashes to.
  defp guess(site_id, visitor),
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

  @typedoc "What `take/3` needs of the order that is being placed."
  @type order :: %{
          required(:id) => String.t(),
          required(:customer) => struct(),
          required(:sales_minor) => non_neg_integer()
        }

  @doc """
  Writes the use of each discount of `applied` by this order, in the caller's transaction (see the moduledoc).
  `sales_minor` is what the buyer pays for it in all.
  """
  @spec take(Applied.t(), order(), String.t()) :: {:ok, [struct()]} | {:refuse, String.t()}
  def take(%Applied{parts: parts} = applied, %{id: _, customer: %Customer{}} = order, site_id) do
    in_transaction!()

    parts
    |> Enum.sort_by(& &1.discount_id)
    |> Enum.reduce_while({:ok, []}, fn part, {:ok, uses} ->
      case use_of(part, applied, order, site_id) do
        {:ok, use} -> {:cont, {:ok, [use | uses]}}
        refused -> {:halt, refused}
      end
    end)
  end

  defp use_of(part, applied, order, site_id) do
    with {:ok, discount} <- held(part.discount_id, site_id),
         :new <- already(discount.id, order.id, site_id),
         :ok <- runs(discount),
         :ok <- not_before(discount, order.customer),
         :ok <- code_left(part.code_id, site_id) do
      {:ok, write(part, applied, order, discount)}
    else
      {:already, use} -> {:ok, use}
      {:refused, reason, discount} -> refused(reason, discount, site_id)
    end
  end

  defp held(id, site_id) do
    case Helpers.lock(id, site_id) do
      {:ok, discount} -> {:ok, discount}
      :error -> {:refused, :unknown, nil}
    end
  end

  defp already(discount_id, order_id, site_id) do
    DiscountUse
    |> Ash.Query.filter(discount_id == ^discount_id and order_id == ^order_id)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> case do
      nil -> :new
      use -> {:already, use}
    end
  end

  defp runs(%{removed_at: nil, state: :on}), do: :ok
  defp runs(%{removed_at: nil, state: state} = discount), do: {:refused, state, discount}
  defp runs(discount), do: {:refused, :unknown, discount}

  defp not_before(%{once_per_customer: false}, _customer), do: :ok

  defp not_before(discount, customer) do
    case Facts.used?(discount, customer) do
      false -> :ok
      true -> {:refused, :used_before, discount}
    end
  end

  defp code_left(nil, _site_id), do: :ok

  defp code_left(code_id, site_id) do
    case count_code(code_id, 1, site_id) do
      [_counted] -> :ok
      [] -> {:refused, :code_used, nil}
    end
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

  defp refused(reason, discount, site_id) do
    Helpers.count(:refused, site_id, %{reason: reason})
    {:refuse, WhyNot.new(reason, discount && Facts.of_discount(discount)).sentence}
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
      given: summed(uses, &(&1.amount_minor + &1.delivery_minor), currency)
    }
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
