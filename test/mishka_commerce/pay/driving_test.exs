# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.DrivingTest do
  # Money finds its order though what heard of it died, and an order is written once however often it is told.
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Pay, only: [by_hand?: 0, connected: 3, payments: 1, worked: 1]
  import MishkaCommerce.Test.Shop

  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.{Driving, Moves, Payment, Settling}
  alias MishkaCommerce.Test.{Orders, Provider}

  # As the scheduler finds them: due, whatever store they are of.
  defp due(world) do
    trigger = Payment |> AshOban.Info.oban_triggers() |> Enum.find(&(&1.name == :drive))

    Payment
    |> Ash.Query.for_read(trigger.read_action)
    |> Ash.Query.do_filter(trigger.where)
    |> Ash.read!(authorize?: false)
    |> Enum.filter(&(&1.site_id == site_id(world)))
  end

  test "a payment nobody heard of gets its order by the job, and the job is done then" do
    world = shop()
    provider = Provider.start()
    orders = orders(world)
    checkout = opened(world)
    payment = paid(world, provider, checkout)

    # The hook places nothing: it runs under a limit, and nobody repeats it.
    assert Orders.all(orders) == %{}
    assert [%{id: id}] = due(world)
    assert id == payment.id

    drive(payment)
    assert %{order_id: "" <> order, needs: nil, drive_at: nil} = row(world, payment.provider_id)
    assert %{state: :settled, order_id: ^order} = Moves.now(checkout)
    assert due(world) == []

    # Told again it is not placed again.
    drive(payment)
    Provider.tell(world, provider, payment.provider_id)
    drives(world)
    assert [{^order, :ok}] = Orders.said(orders)
  end

  test "money that has its order is never a stranger's, and no press sends it away as money too much" do
    world = shop()
    provider = Provider.start()
    orders(world)
    payment = paid(world, provider, opened(world))
    drive(payment)
    now = row(world, payment.provider_id)
    assert %{order_id: "" <> _, needs: nil} = now

    now = Ash.Seed.update!(now, %{reference: "KC-10476"}, tenant: now.site_id)
    assert :ok = Settling.arrived(now)
    assert %{needs: nil} = row(world, payment.provider_id)

    for reason <- [nil, :not_from_shop, :paid_twice, :no_order, :money_gone] do
      now = Ash.Seed.update!(now, %{needs: reason}, tenant: now.site_id, force?: true)
      assert {:error, "" <> _} = Pay.give_back(now, as(world))
      assert %{given_back_at: nil, order_id: "" <> _} = row(world, payment.provider_id)
    end

    drives(world)
    assert Provider.now(provider).payments[payment.provider_id][:refunded] == nil
  end

  test "a shop that falls over as it writes the order is asked again" do
    world = shop()
    provider = Provider.start()
    orders = orders(world)
    checkout = opened(world)
    payment = paid(world, provider, checkout)
    Orders.next(orders, :crash)

    ExUnit.CaptureLog.capture_log(fn -> drive(payment) end)
    now = row(world, payment.provider_id)
    assert %{order_id: nil, needs: :no_order, drive_tries: 1} = now
    assert DateTime.after?(now.drive_at, DateTime.utc_now())
    assert [%{id: id}] = needs_you(world)
    assert id == payment.id

    drive(now)
    assert %{drive_at: nil, drive_tries: 0, needs: nil} = row(world, payment.provider_id)
    assert map_size(Orders.all(orders)) == 1
  end

  test "money held on the card and taken a week later settles its order, though nobody heard" do
    world = shop() |> setting("commerce.pay.capture_when_sent", true)
    provider = Provider.start()
    orders = orders(world)
    checkout = opened(world)
    payment = paid(world, provider, checkout)
    drive(payment)
    assert %{state: :held} = Moves.now(checkout)
    assert due(world) == []

    now = silently(world, payment.provider_id, status: "paid")
    assert Moves.now(checkout).state == :held
    assert [_waits] = due(world)
    drive(now)
    assert %{state: :settled} = Moves.now(checkout)
    assert [{order, :ok}, {order, :held}] = Orders.said(orders)
  end

  test "a payment of which nothing was taken leaves its order waiting" do
    world = shop() |> setting("commerce.pay.capture_when_sent", true)
    provider = Provider.start()
    orders = orders(world)
    checkout = opened(world)
    payment = paid(world, provider, checkout)
    drive(payment)
    held = row(world, payment.provider_id)
    assert %{order_id: "" <> _, status: :authorized} = held

    assert Driving.todo(held) == nil
    drive(held)
    assert %{state: :held} = Moves.now(checkout)
    assert [{_order, :held}] = Orders.said(orders)
  end

  test "money that is let go, though nobody heard, closes its attempt and tells a person" do
    world = shop() |> setting("commerce.pay.capture_when_sent", true)
    provider = Provider.start()
    orders(world)
    checkout = opened(world)
    payment = paid(world, provider, checkout)
    drive(payment)

    world |> silently(payment.provider_id, status: "canceled") |> drive()
    assert %{state: :closed} = Moves.now(checkout)
    assert [%{needs: :money_gone}] = needs_you(world)
  end

  test "an order paid by hand is placed unpaid, and settled when a person marks it" do
    if by_hand?() do
      world = shop() |> connected("offline", mode: :live)
      orders = orders(world)
      checkout = opened(world, %{way: "offline:bank_transfer"})
      worked(world)
      drives(world)
      assert %{state: :waiting} = Moves.now(checkout)

      [payment] = payments(world)
      Ash.update!(payment, %{}, [action: :mark_paid] ++ as(world))
      drives(world)
      assert %{state: :settled} = Moves.now(checkout)
      assert [{order, :ok}, {order, :waiting}] = Orders.said(orders)
    end
  end

  test "the page the buyer comes back to places the order itself" do
    world = shop()
    provider = Provider.start()
    orders = orders(world)
    checkout = opened(world)
    assert Pay.place_order(checkout) == :later
    Provider.pay(provider, checkout.checkout_id)
    {:ok, now} = Pay.refresh(checkout)
    assert Pay.place_order(now) == :done
    assert map_size(Orders.all(orders)) == 1
  end

  test "an order that costs nothing asks no provider and is paid in full" do
    world = shop()
    MishkaPay.Test.stub_http(fn _conn -> raise "a provider was asked" end)
    orders = orders(world)
    cart = Ecto.UUID.generate()
    free = %{cart_id: cart, costs: 0, way: nil}

    assert {:ok, %{url: nil, checkout: checkout}} = press(world, free)
    assert {:ok, %{checkout: %{id: id}}} = press(world, free)
    assert id == checkout.id
    refute Pay.paid_in_full?(checkout)

    assert Pay.place_order(checkout) == :done
    assert Pay.place_order(checkout) == :done
    assert [{order, :already}, {order, :ok}] = Orders.said(orders)
    assert %{state: :settled, payment_id: nil} = Moves.now(checkout)
    assert Pay.paid_in_full?(checkout)

    assert {:error, "This cart is ordered already."} =
             press(world, %{free | costs: 0} |> Map.put(:attempt, 2))
  end

  test "an order that costs nothing is no way around one that costs something" do
    world = shop()
    Provider.start()
    dear = opened(world)

    order = %{
      id: Ecto.UUID.generate(),
      cart_id: dear.cart_id,
      cart_version: "v1",
      total: usd(5000)
    }

    assert {:error, :not_paid} = Pay.settle(dear, nil, order)

    {:ok, %{checkout: free}} = press(world, %{costs: 0, way: nil})
    order = %{order | cart_id: free.cart_id}
    assert {:error, :another_total} = Pay.settle(free, nil, order)
  end

  test "what asks a provider raises inside a transaction" do
    world = shop()
    provider = Provider.start()
    checkout = opened(world)
    payment = paid(world, provider, checkout)

    for ask <- [
          fn -> press(world) end,
          fn -> rest(world, %{id: Ecto.UUID.generate(), total: usd(1)}) end,
          fn -> Pay.cart_changed(site_id(world), checkout.cart_id, "v2") end,
          fn -> Pay.order_changed(site_id(world), %{id: Ecto.UUID.generate(), total: usd(1)}) end,
          fn -> Pay.refresh(checkout) end,
          fn -> Pay.place_order(checkout) end,
          fn -> Pay.capture(payment) end,
          fn -> Pay.refund(payment, usd(1), reference: "r") end,
          fn -> Pay.accept(payment, as(world)) end
        ] do
      assert_raise ArgumentError, ~r/after the commit/, fn ->
        MishkaCommerce.Repo.transaction(ask)
      end
    end
  end

  describe "a person who accepts" do
    setup do
      world = shop()
      provider = Provider.start()
      Provider.set(provider, closes: false)
      orders = orders(world)
      cart = Ecto.UUID.generate()
      old = opened(world, %{cart_id: cart, costs: 5000})
      new = opened(world, %{cart_id: cart, costs: 9000, cart_version: "v2", attempt: 2})
      payment = paid(world, provider, old)
      drive(payment)
      assert Orders.all(orders) == %{}
      %{world: world, provider: provider, orders: orders, cart: cart, new: new, payment: payment}
    end

    test "gets the order of exactly what was paid for, though the cart is another one now", now do
      assert {:ok, %{order_id: "" <> _, needs: nil}} = Pay.accept(now.payment, as(now.world))
      assert %{total: total} = Orders.all(now.orders)[now.cart]
      assert total == usd(5000)
      assert %{state: :superseded} = Moves.now(now.new)
    end

    test "reads that a thing is sold out, and can still give the money back", now do
      Orders.next(now.orders, {:refuse, "The mug is sold out."})
      assert {:error, "The mug is sold out."} = Pay.accept(now.payment, as(now.world))
      assert %{accepted_at: nil, needs: :superseded} = row(now.world, now.payment.provider_id)
      assert [_still] = needs_you(now.world)
      assert {:ok, %{status: :refunded}} = sent_back(now.world, now.payment, as(now.world))
      assert Orders.all(now.orders) == %{}
    end

    test "reads that the bank asks for the money back, and the job leaves it alone until that is over",
         now do
      charge = &%{"latest_charge" => %{"object" => "charge", "id" => "ch_1", "disputed" => &1}}
      id = now.payment.provider_id
      Provider.put(now.provider, :payments, id, charge.(true))
      Provider.tell(now.world, now.provider, id)

      assert {:error, "This money is not all there" <> _} =
               Pay.accept(row(now.world, id), as(now.world))

      drives(now.world)
      assert %{accepted_at: nil, order_id: nil, drive_at: nil} = row(now.world, id)
      assert [_a_person_sees_it] = needs_you(now.world)

      Provider.put(now.provider, :payments, id, charge.(false))
      Provider.tell(now.world, now.provider, id)
      assert {:ok, %{order_id: "" <> _}} = Pay.accept(row(now.world, id), as(now.world))
    end

    test "does it only through what does the whole of it", now do
      assert {:error, %Ash.Error.Invalid{}} =
               Ash.update(now.payment, %{}, [action: :accept] ++ as(now.world))

      assert %{accepted_at: nil, given_back_at: nil} = row(now.world, now.payment.provider_id)
    end
  end

  test "a sale of another store on the same account is seen here, and nobody here can touch it" do
    provider = Provider.start()
    kiln = shop()
    sale = paid(kiln, provider, opened(kiln))
    matcha = shop(kiln, :matcha)
    orders = orders(matcha)
    Provider.tell(matcha, provider, sale.provider_id)

    assert [%{needs: :not_from_shop} = seen] = payments(matcha)
    assert needs_you(matcha) == []
    assert {:error, _said} = Pay.accept(seen, as(matcha))
    assert {:error, _said} = Pay.give_back(seen, as(matcha))
    assert {:error, _said} = Pay.refund(seen, usd(100), reference: "r")
    drives(matcha)
    assert Orders.all(orders) == %{}
    assert Provider.now(provider).payments[sale.provider_id][:refunded] == nil
    assert [%{needs: :no_order}] = payments(store(matcha, :kiln))
  end
end
