# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.SettlingTest do
  use MishkaCommerce.Test.Case, async: true

  import Ecto.Query, only: [from: 2]
  import MishkaCommerce.Test.Pay

  alias MishkaCommerce.{Money, Pay, Repo}

  @paid "payment_intent.succeeded"

  defp money(minor, currency \\ "USD"), do: Money.new(minor, currency) |> elem(1)

  # A checkout of the current store, opened with the keys it is in now.
  defp opened(world, minor \\ 5000) do
    {:ok, %{checkout: checkout}} =
      world
      |> switch("provider_tax", false)
      |> site_id()
      |> Pay.checkout(%{
        way: "stripe:card",
        cart_id: Ecto.UUID.generate(),
        cart_version: "v1",
        snapshot: %{"lines" => []},
        attempt: 1,
        total: money(minor),
        tax: nil,
        success_url: "https://shop.test/a",
        cancel_url: "https://shop.test/b"
      })

    checkout
  end

  # The provider's word of a payment that names `checkout`, worked as the job does.
  defp paid(world, id, checkout, more \\ %{}, opts \\ []) do
    said =
      Map.merge(
        %{
          "amount" => checkout.total_minor,
          "metadata" => %{"mishka_pay_reference" => checkout.id}
        },
        more
      )

    world |> bank(%{id => said}) |> message(@paid, id, opts) |> worked()
    Enum.find(payments(world), &(&1.provider_id == id))
  end

  defp shop, do: world() |> store(:kiln) |> connected() |> bank()
  defp id, do: Ecto.UUID.generate()

  defp mode(world, mode) do
    MishkaCommerce.set_provider_mode!(connection(world), mode,
      tenant: site_id(world),
      authorize?: false
    )

    world
  end

  # The order of a checkout as it was asked for, and what a caller says otherwise.
  defp settle(checkout, payment, id, other \\ %{}) do
    order = %{
      id: id,
      cart_id: checkout.cart_id,
      cart_version: checkout.cart_version,
      total: Pay.Checkout.total(checkout)
    }

    Pay.settle(checkout, payment, Map.merge(order, other))
  end

  defp stored(checkout) do
    MishkaCommerce.pay_checkout!(checkout.id, tenant: checkout.site_id, authorize?: false)
  end

  defp rewrite(payment, changes) do
    Repo.update_all(
      from(p in "mishka_commerce_payments", where: p.provider_id == ^payment.provider_id),
      set: changes
    )
  end

  test "a payment settles its own checkout, once, and says so with no amount" do
    settle = [:mishka_cms, :commerce_pay, :settle]
    world = shop()
    MishkaCommerce.Test.watch_telemetry([settle], site_id(world))
    checkout = opened(world)
    payment = paid(world, "pi_1", checkout)
    order = id()

    assert {:ok, %{state: :settled, order_id: ^order, key_set: :test}} =
             settle(checkout, payment, order)

    assert_received {:telemetry, ^settle, %{count: 1}, %{outcome: :ok} = said}
    refute inspect(said) =~ "5000"
    assert {:already, %{order_id: ^order}} = settle(checkout, payment, order)
    assert {:error, :another_order} = settle(checkout, payment, id())
    assert [%{order_id: ^order}] = payments(world)
    assert Pay.paid_in_full?(checkout)
  end

  test "a test payment never settles what was opened live, nor a live one what was opened in test" do
    world = shop()
    test = opened(world)
    live = world |> mode(:live) |> opened()
    assert {test.key_set, live.key_set} == {:test, :live}

    # The payment names the other checkout, as somebody who reaches the provider's test account could write.
    assert {:error, :another_key_set} = settle(live, paid(world, "pi_test", live), id())

    crossed = paid(world, "pi_live", test, %{}, set: :live)
    assert crossed.key_set == :live
    assert {:error, :another_key_set} = settle(test, crossed, id())

    # What was opened in test and is paid after the store went live is still a test order.
    late = paid(world, "pi_late", test)
    assert {:error, :another_checkout} = settle(live, late, id())
    assert {:ok, %{key_set: :test}} = settle(test, late, id())
    assert stored(live).state == :open
  end

  test "another store's payment of the same amount settles nothing here" do
    world = world() |> store(:kiln) |> connected() |> store(:matcha) |> connected() |> bank()
    matcha = opened(world)
    kiln = world |> store(:kiln) |> opened()

    theirs = paid(world, "pi_theirs", matcha)
    assert {:error, :another_store} = settle(kiln, theirs, id())

    # Even one that names this store's checkout.
    named = paid(world, "pi_named", kiln)
    assert named.site_id == matcha.site_id
    assert {:error, :another_store} = settle(kiln, named, id())

    # And a struct with the store's id written over is read again as what it is.
    assert {:error, :gone} = settle(kiln, %{named | site_id: kiln.site_id}, id())
    assert stored(kiln).state == :open
  end

  test "another checkout of the store, another amount and another currency are refused" do
    world = shop()
    [one, two] = [opened(world), opened(world)]
    payment = paid(world, "pi_1", one)
    assert {:error, :another_checkout} = settle(two, payment, id())

    # The caller's own idea of the terms counts for nothing: the stored ones do.
    assert {:error, :another_amount} =
             settle(%{two | total_minor: 1}, paid(world, "pi_2", two, %{"amount" => 1}), id())

    three = opened(world)

    assert {:error, :another_currency} =
             settle(three, paid(world, "pi_3", three, %{"currency" => "eur"}), id())

    nameless = paid(world, "pi_4", three, %{"metadata" => %{}})
    assert {:error, :another_checkout} = settle(three, nameless, id())
  end

  test "an order that is not the cart that was paid is refused, dearer or cheaper" do
    world = shop()
    checkout = opened(world)
    payment = paid(world, "pi_1", checkout)

    for {other, reason} <- [
          {%{total: money(9000)}, :another_total},
          {%{total: money(5000, "EUR")}, :another_total},
          {%{cart_version: "v2"}, :cart_changed},
          {%{cart_id: id()}, :another_cart}
        ] do
      assert {:error, ^reason} = settle(checkout, payment, id(), other)
    end

    # The payment is good, so it still waits for its own order.
    assert [%{needs: :no_order, order_id: nil}] = payments(world)
    assert {:ok, _settled} = settle(checkout, payment, id())
    assert [%{needs: nil}] = payments(world)
  end

  test "one payment for two orders at once settles one" do
    world = shop()
    checkout = opened(world)
    payment = paid(world, "pi_1", checkout)

    answers =
      1..6
      |> Task.async_stream(fn _order -> settle(checkout, payment, id()) end)
      |> Enum.map(fn {:ok, answer} -> answer end)

    assert [{:ok, %{order_id: order}}] = Enum.filter(answers, &match?({:ok, _checkout}, &1))
    assert Enum.count(answers, &(&1 == {:error, :another_order})) == 5
    assert stored(checkout).order_id == order
  end

  test "a refusal leaves the caller's own transaction standing" do
    world = shop()
    [one, two] = [opened(world), opened(world)]
    payment = paid(world, "pi_1", one)

    assert {:ok, {:kept, {:error, :another_checkout}}} =
             Ash.transaction(Pay.Checkout, fn -> {:kept, settle(two, payment, id())} end)

    assert {:ok, {:kept, {:ok, _settled}}} =
             Ash.transaction(Pay.Checkout, fn -> {:kept, settle(one, payment, id())} end)
  end

  test "one order paid twice keeps the first payment, and names the second" do
    world = shop()
    checkout = opened(world)
    order = id()
    assert {:ok, _settled} = settle(checkout, paid(world, "pi_1", checkout), order)
    assert {:error, :paid_twice} = settle(checkout, paid(world, "pi_2", checkout), order)
  end

  test "money that was given back, partly taken, disputed or never came is not paid in full" do
    world = shop()

    for {changes, reason} <- [
          {[status: "partially_refunded", amount_refunded: Decimal.new(1)], :refunded},
          {[amount_refunded: Decimal.new(1)], :refunded},
          {[status: "refunded"], :refunded},
          {[amount_captured: Decimal.new(10)], :partly_taken},
          {[disputed: true], :disputed},
          {[status: "failed"], :not_paid},
          {[status: "authorized"], :not_paid}
        ] do
      checkout = opened(world)
      payment = paid(world, "pi_#{System.unique_integer([:positive])}", checkout)
      rewrite(payment, changes)
      # The struct still says paid: it is read again.
      assert payment.status == :paid
      assert settle(checkout, payment, id()) == {:error, reason}
    end
  end

  test "an order that was paid is no longer, once its money goes back or is disputed" do
    world = shop()
    checkout = opened(world)
    payment = paid(world, "pi_1", checkout)
    order = id()
    assert {:ok, _settled} = settle(checkout, payment, order)
    assert Pay.paid_in_full?(checkout)

    dispute = %{
      site_id: payment.site_id,
      provider: "stripe",
      provider_id: "du_1",
      key_set: :test,
      payment_id: "pi_1",
      status: :needs_response,
      amount: Decimal.new(1),
      currency: "USD",
      synced_at: DateTime.utc_now()
    }

    row = Ash.Seed.seed!(Pay.Dispute, dispute, tenant: payment.site_id)
    refute Pay.paid_in_full?(checkout)
    Ash.Seed.update!(row, %{status: :won})
    assert Pay.paid_in_full?(checkout)
    rewrite(payment, amount_refunded: Decimal.new(1))
    refute Pay.paid_in_full?(checkout)
  end

  test "money held on the card holds the order, and settles it once it is taken" do
    world = shop() |> setting("commerce.pay.capture_when_sent", true)
    checkout = opened(world)
    assert checkout.hold
    payment = paid(world, "pi_1", checkout)
    order = id()
    rewrite(payment, status: "authorized")
    assert {:held, %{state: :held}} = settle(checkout, payment, order)
    assert {:held, %{state: :held}} = settle(checkout, payment, order)
    refute Pay.paid_in_full?(checkout)
    rewrite(payment, status: "paid")
    assert {:error, :another_order} = settle(checkout, payment, id())
    assert {:ok, %{state: :settled}} = settle(checkout, payment, order)
  end

  test "it takes a stored checkout and nothing looser, and no person writes one" do
    world = shop() |> person(:owner)
    checkout = opened(world)
    payment = paid(world, "pi_1", checkout)

    assert_raise FunctionClauseError, fn ->
      loose = Function.identity(%{total: money(5000)})

      Pay.settle(loose, payment, %{
        id: id(),
        cart_id: id(),
        cart_version: "v1",
        total: money(5000)
      })
    end

    for action <- [:system_move, :system_to_close] do
      assert {:error, %Ash.Error.Forbidden{}} =
               Ash.update(
                 checkout,
                 %{page: "cs_1"} |> Map.reject(fn _page -> action == :system_move end),
                 [action: action] ++ as(world)
               )
    end
  end

  test "money goes back in its own currency only" do
    world = shop()
    payment = paid(world, "pi_1", opened(world))
    assert {:error, sentence} = Pay.refund(payment, money(100, "EUR"), reference: "r")
    assert sentence =~ "currency"
  end
end
