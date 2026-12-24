# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Placing do
  @moduledoc """
  Writes the order of an attempt to pay. `MishkaCommerce.Pay.Driving` calls it, for the provider's message, for the buyer who comes
  back and for a job that tries again, as often as it takes: one cart gives one order (ADR 0007).

  ## The first time

  The plugins are asked before the transaction (`commerce:order:before_place`), and then, all in one:

    1. the cart is held, so of two at once the second finds the order of the first;
    2. the payment is settled for the id the order will have (`MishkaCommerce.Pay.settle/3`). What it refuses writes nothing;
    3. the customer, the discounts, the store credit and the stock are taken, in this order for everybody
       (`MishkaCommerce.Orders.Taking`);
    4. the number is taken last, since every order of the store waits for it;
    5. the order, its lines and its history are written, and its money is counted.

  Anything that fails takes all of it back. What a buyer can be told is a sentence: something is sold out, a code is used up, a
  plugin refused. The payment then waits for a person, who presses Accept or gives the money back.

  Once a person accepted the payment, a discount that is over does not stop it any more: the buyer paid that price. The order says
  so in its history, and no use is written.

  ## Every other time

  The order is there: the payment is settled with it, and its money counted again.

  An order that was cancelled takes no money. The gate has the last word on it under the lock of the order, so a payment and a
  cancel at the same moment end in one of two ways: the money is the order's and the cancel is refused, or the order is ended
  and the money waits in "Needs you" with the order it came for (`MishkaCommerce.Pay.late/2`). It takes no stock and frees none.

  ## A test

  An attempt with test keys writes a test order: no stock, no discount, no credit, no customer, and a number of its own row.

  Test money pays only a test order, and real money only a real one. What comes with the other keys is refused here before it is
  settled, so the payment stays without an order and waits for a person, who can give it back.

  ## Telemetry

  `[:mishka_cms, :commerce_orders, :placed]`, `%{count: 1, lines: n}`, `%{site_id:, order_id:, channel:, test:}`, once for each order,
  after the commit.
  """

  @behaviour MishkaCommerce.Pay.Placing

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias AshPostgres.DataLayer.Info
  alias MishkaCommerce.{Amount, Events, Pay}
  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Orders.{Counting, Facts, Flow, Order, Taking, TaxTold, Unpaid}
  alias MishkaCommerce.Pay.{Checkout, Placing}
  alias MishkaCommerce.Resources.Changes.Ask

  @event [:mishka_cms, :commerce_orders, :placed]
  @same [
    :language,
    :email,
    :customer_name,
    :items,
    :discount,
    :delivery_price,
    :tax_total,
    :credit,
    :total,
    :tax_included,
    :discount_code
  ]
  @shapes [:ship_to, :bill_to, :delivery, :tax, :discounts]

  @impl true
  def place(%Checkout{} = checkout, payment) do
    case Snapshot.of(checkout) do
      nil -> again(checkout, payment)
      snapshot -> of_cart(checkout, payment, snapshot)
    end
  end

  @impl true
  def money_moved(order_id, site_id) do
    with {:ok, %Order{} = order} <- Counting.count(order_id, site_id), do: TaxTold.tell(order)
  end

  @doc """
  Writes an order a person of the store makes, of what the snapshot says, as `opts[:actor]`. `id` names it: asked twice with one
  id it is one order. Nothing is paid yet: `MishkaCommerce.Pay.checkout_order/3` asks for the money. With `opts[:paid_before]` that person has
  it already, so no email asks the buyer for it.
  """
  @spec by_hand(String.t(), Snapshot.t(), keyword()) ::
          {:ok, Order.t()} | {:refuse, String.t()} | {:error, term()}
  def by_hand(id, %Snapshot{} = snapshot, opts) do
    site_id = Keyword.fetch!(opts, :tenant)

    given = %{
      id: id,
      site_id: site_id,
      cart_id: nil,
      channel: :admin,
      way: opts[:way],
      paid_before: opts[:paid_before] == true,
      test: false,
      accepted: false,
      actor: opts[:actor]
    }

    with nil <- order(id, site_id),
         :ok <- may(given, snapshot) do
      Order
      |> Placing.all_or_nothing(fn ->
        held("order:" <> id)
        id |> order(site_id) |> made(given, snapshot)
      end)
      |> told()
    else
      %Order{} = order -> {:ok, order}
      {:refuse, sentence} -> {:refuse, sentence}
    end
  end

  defp of_cart(%{cart_id: cart_id, site_id: site_id} = checkout, payment, snapshot) do
    given = %{
      id: Ash.UUIDv7.generate(),
      site_id: site_id,
      cart_id: cart_id,
      channel: :checkout,
      way: if(payment, do: checkout.way),
      test: checkout.key_set == :test,
      accepted: payment != nil and payment.accepted_at != nil,
      actor: nil
    }

    with nil <- of_this_cart(cart_id, site_id),
         :ok <- may(given, snapshot) do
      Order
      |> Placing.all_or_nothing(fn ->
        held("order:" <> cart_id)
        cart_id |> of_this_cart(site_id) |> placed(checkout, payment, given, snapshot)
      end)
      |> answered()
    else
      %Order{} -> again(checkout, payment)
      {:refuse, sentence} -> {:refuse, sentence}
    end
  end

  defp may(%{site_id: site_id} = given, snapshot) do
    facts = Facts.of_snapshot(snapshot, Map.take(given, [:id, :test, :channel]))

    case Ask.ask(Events.order_before_place(), %{order: facts}, site_id, :number) do
      {:ok, _context} -> :ok
      {:error, %{message: sentence}} -> {:refuse, sentence}
    end
  end

  defp made(nil, given, snapshot),
    do: with({:ok, order} <- written(given, snapshot), do: {:new, order})

  defp made(order, _given, _snapshot), do: {:ok, order}

  defp placed(nil, checkout, payment, given, snapshot),
    do: first(checkout, payment, given, snapshot)

  defp placed(order, checkout, payment, _given, _snapshot), do: settled(checkout, payment, order)

  defp first(checkout, payment, given, snapshot) do
    asked = %{
      id: given.id,
      cart_id: checkout.cart_id,
      cart_version: checkout.cart_version,
      total: snapshot.total
    }

    with {state, %Checkout{}} = answer when state != :error <-
           Pay.settle(checkout, payment, asked),
         {:ok, order} <- written(given, snapshot) do
      {:new, order, answer}
    end
  end

  defp again(%{cart_id: cart_id, site_id: site_id, for_order_id: for_id} = checkout, payment) do
    Order
    |> Placing.all_or_nothing(fn ->
      held("order:" <> cart_id)

      order =
        if for_id, do: Counting.locked(for_id, site_id), else: of_this_cart(cart_id, site_id)

      settled(checkout, payment, order)
    end)
    |> answered()
  end

  defp settled(_checkout, _payment, nil), do: {:error, :no_order}

  defp settled(%{state: :settled} = checkout, _payment, %{state: :ended}),
    do: {:already, checkout}

  defp settled(_checkout, _payment, %{state: :ended}), do: {:error, :order_ended}

  defp settled(%{key_set: :test}, _payment, %{test: false}),
    do: {:refuse, gettext("This is test money, and the order is real.")}

  defp settled(%{key_set: :live}, _payment, %{test: true}),
    do: {:refuse, gettext("This is real money, and the order is a test. Give it back.")}

  defp settled(checkout, payment, %{id: id, site_id: site_id} = order) do
    asked = %{
      id: id,
      cart_id: order.cart_id,
      cart_version: checkout.cart_version,
      total: order.total
    }

    with {state, %Checkout{}} = answer when state != :error <-
           Pay.settle(checkout, payment, asked),
         {:ok, _order} <- Counting.count(id, site_id),
         do: answer
  end

  defp answered({:new, order, answer}) do
    {:ok, _order} = told({:new, order})
    answer
  end

  defp answered({:error, error}), do: Taking.refusal(error)
  defp answered(answer), do: answer

  defp told({:new, %{id: id, site_id: site_id} = order}) do
    order = Ash.load!(order, :lines, tenant: site_id, authorize?: false)

    :telemetry.execute(@event, %{count: 1, lines: length(order.lines)}, %{
      site_id: site_id,
      order_id: id,
      channel: order.channel,
      test: order.test
    })

    {:ok, order}
  end

  defp told({:error, error}), do: Taking.refusal(error)
  defp told(answer), do: answer

  defp held(name) do
    Info.repo(Order, :mutate).query!("SELECT pg_advisory_xact_lock(hashtextextended($1, 0))", [
      name
    ])
  end

  defp order(id, site_id) do
    Ash.get!(Order, id, tenant: site_id, authorize?: false, not_found_error?: false)
  end

  defp of_this_cart(cart_id, site_id) do
    Order
    |> Ash.Query.filter(cart_id == ^cart_id)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
  end

  defp written(%{site_id: site_id} = given, snapshot) do
    [placed | _later] = Flow.steps(site_id)

    with {:ok, taken} <- Taking.take(given, snapshot),
         {:ok, order} <- row(given, snapshot, taken, placed) do
      Counting.count(order.id, site_id)
    end
  end

  defp row(%{site_id: site_id} = given, snapshot, taken, placed) do
    now = DateTime.utc_now()
    nothing = Amount.of(snapshot.currency, 0)

    facts =
      snapshot
      |> Map.take(@same)
      |> Map.merge(Map.take(given, [:id, :test, :channel, :cart_id]))
      |> Map.merge(Map.new(@shapes, &{&1, data(Map.fetch!(snapshot, &1))}))
      |> Map.merge(%{
        number: taken.number,
        customer_id: taken.customer && taken.customer.id,
        named: taken.named,
        payment_way: given.way,
        paid_before: Map.get(given, :paid_before, false),
        paid: nothing,
        refunded: nothing,
        custom: data(snapshot.custom) || %{},
        placed_at: now,
        step_id: placed.id,
        step_key: placed.key,
        step_since: now,
        unpaid_until: Unpaid.until(given, snapshot, now),
        lines: Enum.map(snapshot.lines, &Map.from_struct/1),
        no_discount: taken.no_discount
      })

    Order
    |> Changeset.for_create(:system_place, facts,
      tenant: site_id,
      actor: given.actor,
      authorize?: false
    )
    |> Ash.create()
  end

  defp data(nil), do: nil
  defp data(shape), do: Shapes.to_data(shape)
end
