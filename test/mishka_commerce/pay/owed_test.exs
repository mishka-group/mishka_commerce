# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.OwedTest do
  # What an order owes, a second payment of it, and what goes back.
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Pay, only: [minor: 1, payments: 1]
  import MishkaCommerce.Test.Shop

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.{Moves, Tending}
  alias MishkaCommerce.Test.{Orders, Provider}

  @nothing "There is nothing to pay."

  defp ordered(world, more \\ %{}) do
    provider = Provider.start()
    orders = orders(world)
    checkout = opened(world, more)
    payment = paid(world, provider, checkout)
    drive(payment)
    order = Orders.all(orders)[checkout.cart_id]
    now = row(world, payment.provider_id)
    %{provider: provider, orders: orders, checkout: checkout, payment: now, order: order}
  end

  defp minors(world, %{id: id, total: total}) do
    figures = Pay.figures(site_id(world), id, total)

    for name <- [:paid, :refunded, :going_back, :coming, :owed, :to_ask],
        into: %{},
        do: {name, minor(Map.fetch!(figures, name))}
  end

  # Without the marks that keep an amount together in a line written from right to left.
  defp refused({:error, sentence}), do: String.replace(sentence, ["\u2068", "\u2069"], "")

  defp holds(world), do: setting(world, "commerce.pay.capture_when_sent", true)

  test "an order whose money was let go is paid again, once, and is no second order" do
    world = holds(shop())
    %{provider: provider, order: order} = first = ordered(world)
    assert %{owed: 5000, coming: 5000, to_ask: 0} = minors(world, order)
    assert {:error, @nothing} = rest(world, order)

    Provider.put(provider, :payments, first.payment.provider_id, %{"status" => "canceled"})
    Provider.tell(world, provider, first.payment.provider_id)
    assert [%{needs: :money_gone}] = needs_you(world)
    assert %{owed: 5000, to_ask: 5000} = minors(world, order)

    setting(world, "commerce.pay.capture_when_sent", false)
    assert {:ok, %{url: url, checkout: again}} = rest(world, order)
    assert {:ok, %{url: ^url, checkout: %{id: id}}} = rest(world, order)
    assert id == again.id
    assert minor(again.total) == 5000

    world |> paid(provider, again) |> drive()
    assert %{state: :settled, order_id: order_id} = Moves.now(again)
    assert order_id == order.id
    assert %{paid: 5000, owed: 0} = minors(world, order)
    assert Pay.paid_in_full?(again)
    assert {:error, @nothing} = rest(world, order)
    assert map_size(Orders.all(first.orders)) == 1
  end

  test "an order made dearer is asked for the rest, and one made cheaper meanwhile for nothing" do
    world = shop()
    %{provider: provider, order: order, checkout: checkout} = now = ordered(world)
    dearer = %{order | total: usd(7000)}
    Orders.costs(now.orders, checkout.cart_id, dearer.total)

    assert {:ok, %{checkout: rest}} = rest(world, dearer)
    assert minor(rest.total) == 2000
    # Another way ends the one before; the same sum of the same order is never open twice.
    assert [_one] = world |> attempts() |> Enum.filter(&Moves.payable?/1)

    :ok = Pay.order_changed(site_id(world), dearer)
    assert %{state: :open} = Moves.now(rest)
    :ok = Pay.order_changed(site_id(world), order)
    assert %{state: :superseded} = Moves.now(rest)
    assert Provider.now(provider).pages[rest.checkout_id].status == "expired"

    assert {:ok, %{checkout: rest}} = rest(world, dearer)
    world |> paid(provider, rest) |> drive()
    assert %{paid: 7000, owed: 0} = minors(world, dearer)
    assert Pay.paid_in_full?(checkout)
  end

  test "a rest that is paid after the order owes nothing more waits for a person" do
    world = shop()
    now = ordered(world)
    dearer = %{now.order | total: usd(7000)}
    {:ok, %{checkout: rest}} = rest(world, dearer)

    # Nobody said that the order costs less again.
    payment = paid(world, now.provider, rest)
    drive(payment)
    assert [%{needs: :paid_twice, order_id: nil, id: id}] = needs_you(world)
    assert id == payment.id
    Provider.tell(world, now.provider, payment.provider_id)
    assert [%{needs: :paid_twice}] = needs_you(world)
    assert {:ok, %{status: :refunded}} = sent_back(world, payment, as(world))
    assert %{paid: 5000, owed: 0} = minors(world, now.order)
  end

  test "a part that is taken of held money settles the order, which owes the rest" do
    world = holds(shop())

    %{provider: provider, payment: payment, checkout: checkout, order: order} =
      now = ordered(world)

    took = %{"status" => "succeeded", "amount_received" => 3000}
    Provider.put(provider, :payments, payment.provider_id, took)
    Provider.tell(world, provider, payment.provider_id)
    drives(world)

    assert %{state: :settled} = Moves.now(checkout)
    assert [{_id, :part} | _held] = Orders.said(now.orders)
    refute Pay.paid_in_full?(checkout)
    assert %{paid: 3000, owed: 2000, to_ask: 2000} = minors(world, order)

    setting(world, "commerce.pay.capture_when_sent", false)
    {:ok, %{checkout: rest}} = rest(world, order)
    world |> paid(provider, rest) |> drive()
    assert Pay.paid_in_full?(checkout)
  end

  test "held money that failed and came after all settles its order, unless another payment did" do
    world = holds(shop())
    %{provider: provider, payment: %{provider_id: id}, checkout: checkout} = now = ordered(world)

    says = fn status ->
      Provider.put(provider, :payments, id, %{"status" => status})
      Provider.tell(world, provider, id)
      drives(world)
    end

    says.("canceled")
    assert %{state: :closed} = Moves.now(checkout)
    setting(world, "commerce.pay.capture_when_sent", false)
    {:ok, %{checkout: again}} = rest(world, now.order)
    world |> paid(provider, again) |> drive()

    says.("succeeded")
    assert %{state: :closed} = Moves.now(checkout)
    assert %{needs: :paid_twice, order_id: nil} = late = row(world, id)
    assert {:ok, %{status: :refunded}} = sent_back(world, late, as(world))
    assert %{paid: 5000, owed: 0} = minors(world, now.order)
  end

  test "an attempt whose page expired is closed, one whose order is there is not" do
    world = holds(shop())
    %{provider: provider, checkout: held} = ordered(world)
    open = opened(world)

    for checkout <- [held, open] do
      Provider.put(provider, :pages, checkout.checkout_id, %{status: "expired", payment: nil})
      assert {:ok, _read} = Tending.refresh(checkout)
    end

    assert %{state: :held} = Moves.now(held)
    assert %{state: :closed} = Moves.now(open)
  end

  test "a declined card is no end: the page is still looked at" do
    world = shop()
    provider = Provider.start()
    checkout = opened(world)

    declined = %{
      "status" => "requires_payment_method",
      "last_payment_error" => %{"code" => "card_declined"}
    }

    %{status: :failed, provider_id: id} = paid(world, provider, checkout, declined)
    Provider.put(provider, :pages, checkout.checkout_id, %{status: "open", payment: id})

    assert {:ok, %{ended_at: nil, state: :open}} = Tending.refresh(checkout)
    Provider.put(provider, :payments, id, %{"status" => "succeeded"})
    orders(world)
    Provider.tell(world, provider, id)
    drives(world)
    assert %{state: :settled} = Moves.now(checkout)
  end

  describe "money given back" do
    test "is never more than is left, and the provider is not even asked" do
      world = shop()
      %{provider: provider, payment: payment, order: order} = ordered(world)
      assert {:ok, %{id: id}} = Pay.refund(payment, usd(2000), reference: "a")

      assert "Only $30.00 is left to give back." =
               refused(Pay.refund(payment, usd(3001), reference: "b"))

      # The same reference is the same refund, also long after.
      assert {:ok, %{id: ^id}} = Pay.refund(payment, usd(2000), reference: "a")

      assert {:error, "This refund was asked for with another amount."} =
               Pay.refund(payment, usd(1), reference: "a")

      assert %{paid: 5000, refunded: 2000, going_back: 0} = minors(world, order)
      assert {:ok, _all_of_it} = Pay.refund(payment, usd(3000), reference: "c")

      assert {:error, "Nothing is left to give back."} =
               Pay.refund(payment, usd(1), reference: "d")

      assert %{over: 0} = Provider.now(provider)
      assert Provider.now(provider).payments[payment.provider_id].refunded == 5000
    end

    test "counts while nobody knows whether it went, and is the same refund when it is sent again" do
      world = shop()
      %{provider: provider, payment: payment, order: order} = ordered(world)
      Provider.set(provider, down: :lost)
      assert {:error, _trouble} = Pay.refund(payment, usd(4000), reference: "a")
      Provider.set(provider, down: false)

      assert %{refunded: 0, going_back: 4000} = minors(world, order)

      assert "Only $10.00 is left to give back." =
               refused(Pay.refund(payment, usd(2000), reference: "b"))

      assert {:ok, _sent} = Pay.refund(payment, usd(4000), reference: "a")
      assert %{refunded: 4000, going_back: 0} = minors(world, order)
      assert Provider.now(provider).payments[payment.provider_id].refunded == 4000
    end

    test "that the provider refused is not counted" do
      world = shop()
      %{provider: provider, payment: payment, order: order} = ordered(world)
      Provider.put(provider, :payments, payment.provider_id, %{refunded: 4500})
      assert {:error, _refused} = Pay.refund(payment, usd(1000), reference: "a")
      assert %{going_back: 0} = minors(world, order)
    end

    test "is seen by the job when the payment could not be read after it" do
      world = shop()
      %{payment: payment, order: order} = ordered(world)
      at = DateTime.utc_now() |> DateTime.add(-1, :second) |> DateTime.to_iso8601()

      sent = %{
        refunds: [
          %{reference: "a", amount: Amount.kept(usd(100)), state: "sent", id: "re_1", at: at}
        ]
      }

      Pay.Settling.write(payment, :system_going_back, %{
        going_back: sent,
        drive_at: DateTime.utc_now()
      })

      assert %{going_back: 100} = minors(world, order)
      drives(world)
      assert %{going_back: 0} = minors(world, order)
    end
  end

  test "held money is taken only for its order, and the order hears of it at once" do
    world = holds(shop())
    provider = Provider.start()
    orders(world)
    checkout = opened(world)
    payment = paid(world, provider, checkout)
    assert {:error, "This money has no order, so it is not taken."} = Pay.capture(payment)
    drive(payment)
    assert {:ok, _taken} = Pay.capture(payment)
    assert %{state: :settled} = Moves.now(checkout)
    assert [%{status: :paid}] = payments(world)
  end
end
