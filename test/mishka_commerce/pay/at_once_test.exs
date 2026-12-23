# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.AtOnceTest do
  # No sandbox: each has a connection of their own, so the locks and the unique indexes really decide.
  use ExUnit.Case, async: false

  import MishkaCommerce.Test.Pay, only: [made_up: 2, payments: 1]
  import MishkaCommerce.Test.Shop
  import MishkaCommerce.Test.World

  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.{Moves, Way}
  alias MishkaCommerce.Test.{AtOnce, Orders, Provider}

  defp done(answers), do: Enum.count(answers, &match?({:ok, _done}, &1))

  defp committed(fun) do
    AtOnce.committed(fn ->
      world = shop()
      fun.(world, Provider.start(), orders(world))
    end)
  end

  test "the first press of a cart, by five at once, is one attempt with one page" do
    committed(fn world, provider, _orders ->
      asked = %{cart_id: Ecto.UUID.generate()}
      answers = AtOnce.run(5, fn _n -> press(world, asked) end)

      assert done(answers) == 5
      assert [_one] = answers |> Enum.map(fn {:ok, %{url: url}} -> url end) |> Enum.uniq()
      assert [%{state: :open}] = attempts(world)
      assert [_one] = for({_id, %{status: "open"}} <- Provider.now(provider).pages, do: :open)
    end)
  end

  test "the provider's message and the buyer's return, at once, are one order that is told once" do
    committed(fn world, provider, orders ->
      checkout = opened(world)
      id = Provider.pay(provider, checkout.checkout_id)

      AtOnce.run(4, fn
        n when n in [1, 2] ->
          Provider.tell(world, provider, id)
          drives(world)

        _the_buyer ->
          {:ok, now} = Pay.refresh(checkout)
          Pay.place_order(now)
      end)

      drives(world)
      assert %{state: :settled, order_id: order} = Moves.now(checkout)
      assert %{id: ^order} = Orders.all(orders)[checkout.cart_id]
      assert Enum.count(Orders.said(orders), &match?({_id, :ok}, &1)) == 1
      assert [%{needs: nil, order_id: ^order}] = payments(world)
    end)
  end

  test "five refunds at once never ask for more than there is" do
    committed(fn world, provider, _orders ->
      payment = paid(world, provider, opened(world))
      drive(payment)
      answers = AtOnce.run(5, &Pay.refund(payment, usd(2000), reference: "refund-#{&1}"))

      assert done(answers) == 2
      assert %{over: 0, payments: %{} = kept} = Provider.now(provider)
      assert kept[payment.provider_id].refunded == 4000
      assert {:ok, _rest} = Pay.refund(payment, usd(1000), reference: "rest")
    end)
  end

  test "one refund whose job runs three times at once gives back once" do
    committed(fn world, provider, _orders ->
      payment = paid(world, provider, opened(world))
      answers = AtOnce.run(3, fn _n -> Pay.refund(payment, usd(2000), reference: "one") end)
      assert done(answers) == 3
      assert Provider.now(provider).payments[payment.provider_id].refunded == 2000
    end)
  end

  test "two people who give the same money back while two jobs send it are one refund" do
    committed(fn world, provider, _orders ->
      Provider.set(provider, closes: false)
      cart = Ecto.UUID.generate()
      old = opened(world, %{cart_id: cart})
      _new = opened(world, %{cart_id: cart, cart_version: "v2", attempt: 2})
      payment = paid(world, provider, old)
      {:ok, _decided} = Pay.give_back(payment, authorize?: false)

      AtOnce.run(4, fn
        n when n in [1, 2] -> Pay.give_back(payment, authorize?: false)
        _the_job -> drive(row(world, payment.provider_id))
      end)

      drives(world)
      assert %{status: :refunded, give_back_trouble: nil} = row(world, payment.provider_id)
      assert %{over: 0, refunds: [_one]} = Provider.now(provider)
      assert needs_you(world) == []
    end)
  end

  test "held money that is taken and let go at once is a paid order or a person's notice" do
    committed(fn world, provider, _orders ->
      setting(world, "commerce.pay.capture_when_sent", true)
      checkout = opened(world)
      payment = paid(world, provider, checkout)
      drive(payment)

      AtOnce.run(2, fn
        1 -> Pay.capture(payment)
        2 -> MishkaPay.cancel_payment("stripe", payment.provider_id, payment.tenant)
      end)

      Provider.tell(world, provider, payment.provider_id)
      drives(world)
      now = row(world, payment.provider_id)

      case Provider.now(provider).payments[payment.provider_id]["status"] do
        "succeeded" ->
          assert %{status: :paid, needs: nil} = now
          assert %{state: :settled} = Moves.now(checkout)

        "canceled" ->
          assert %{status: :canceled, needs: :money_gone} = now
          assert %{state: :closed} = Moves.now(checkout)
      end
    end)
  end

  test "money that gets its order and is given back at once has the one or the other" do
    committed(fn world, provider, orders ->
      payment = paid(world, provider, opened(world))

      AtOnce.run(2, fn
        1 -> drive(payment)
        2 -> Pay.give_back(payment, authorize?: false)
      end)

      drives(world)
      refunded = Provider.now(provider).payments[payment.provider_id][:refunded] || 0
      assert {map_size(Orders.all(orders)), refunded} in [{1, 0}, {0, 5000}]
    end)
  end

  test "two payments of one order at once: it takes the one and names the other" do
    committed(fn world, provider, orders ->
      setting(world, "commerce.pay.capture_when_sent", true)
      checkout = opened(world)
      held = paid(world, provider, checkout)
      drive(held)
      Provider.put(provider, :payments, held.provider_id, %{"status" => "canceled"})
      Provider.tell(world, provider, held.provider_id)
      order = Orders.all(orders)[checkout.cart_id]
      setting(world, "commerce.pay.capture_when_sent", false)

      answers = AtOnce.run(3, fn _n -> rest(world, order) end)
      assert done(answers) == 3
      assert [open] = world |> attempts() |> Enum.filter(&Moves.payable?/1)

      # The page of the money that was let go comes to life again as the new one is paid.
      Provider.put(provider, :payments, held.provider_id, %{"status" => "succeeded"})
      second = Provider.pay(provider, open.checkout_id)

      AtOnce.run(2, fn n ->
        Provider.tell(world, provider, Enum.at([held.provider_id, second], n - 1))
        drives(world)
      end)

      drives(world)
      assert Pay.figures(site_id(world), order.id, order.total).paid == order.total

      # Which reason depends on who was first. Accepting it says that the order is paid.
      assert [%{needs: needs, order_id: nil} = other] = needs_you(world)
      assert needs in [:paid_twice, :superseded]
      assert {:error, "" <> _} = Pay.accept(other, authorize?: false)
      assert {:ok, %{status: :refunded}} = sent_back(world, other, authorize?: false)
    end)
  end

  defp ways(world) do
    for position <- 0..3 do
      attrs = %{provider: "stripe", method: "way#{position}", position: position}
      opts = [action: :system_keep, tenant: site_id(world), authorize?: false]
      Ash.create!(Way, attrs, opts)
    end
  end

  test "a page from before another move puts a way back where that page shows it" do
    AtOnce.committed(fn ->
      world = world() |> store(:kiln) |> person(:owner)
      [first | _others] = ways(world)
      MishkaCommerce.move_pay_way!(first, 2, as(world))
      MishkaCommerce.move_pay_way!(first, 0, as(world))

      ways = MishkaCommerce.pay_ways!(as(world))
      assert Enum.map(ways, &{&1.method, &1.position}) == for(n <- 0..3, do: {"way#{n}", n})
    end)
  end

  test "ways to pay are moved while another one writes their texts: both are done, in one order" do
    AtOnce.committed(fn ->
      world = world() |> store(:kiln) |> person(:owner)

      ways = ways(world)

      for round <- 1..8 do
        AtOnce.run(4, fn
          n when n in [1, 2] ->
            MishkaCommerce.move_pay_way!(Enum.at(ways, n), rem(round + n, 4), as(world))

          n ->
            opts = [action: :write_buyer_text] ++ as(world)
            Ash.update!(Enum.at(ways, n - 3), %{buyer_text: "Text #{round}"}, opts)
        end)
      end

      assert Enum.map(MishkaCommerce.pay_ways!(as(world)), & &1.position) == [0, 1, 2, 3]
    end)
  end

  test "the keys of a provider are saved while another one changes its mode: both are done" do
    AtOnce.committed(fn ->
      world = world() |> store(:kiln) |> person(:owner)
      keys = %{test_keys: made_up("stripe", :test), live_keys: made_up("stripe", :live)}
      connection = MishkaCommerce.connect_provider!(Map.put(keys, :provider, "stripe"), as(world))

      for round <- 1..36 do
        answers =
          AtOnce.run(3, fn
            1 ->
              MishkaCommerce.save_provider_keys(connection, keys, as(world))

            n ->
              Process.sleep(rem(round, 12))
              mode = Enum.at([:test, :live], n - 2)
              MishkaCommerce.set_provider_mode(connection, mode, as(world))
          end)

        assert done(answers) == 3
      end
    end)
  end
end
