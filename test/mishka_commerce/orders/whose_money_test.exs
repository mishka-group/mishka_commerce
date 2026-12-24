# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.WhoseMoneyTest do
  # Test money, the credit of somebody else, and credit that comes back.
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers, only: [credit: 3, customer: 3, known: 2]
  import MishkaCommerce.Test.Offers, only: [discount: 3, price: 3, segment: 3]
  import MishkaCommerce.Test.Pay, only: [payments: 1]
  import MishkaCommerce.Test.Sales
  import MishkaCommerce.Test.Shop, except: [orders: 1, paid: 3]

  alias MishkaCommerce.Amount
  alias MishkaCommerce.{Buyers, Pay}
  alias MishkaCommerce.Orders.{Counting, Placing}
  alias MishkaCommerce.Test.{Orders, Provider, Shop}

  @mara "mara@example.com"

  defp shop_in(mode) do
    world = shop(world(), :kiln, mode: mode)
    Orders.real(world)
    world
  end

  defp by_hand(world, facts) do
    Placing.by_hand(Ash.UUIDv7.generate(), snapshot(world, facts), tenant: site_id(world))
  end

  defp mode(world, mode) do
    {:ok, _connection} =
      "stripe"
      |> MishkaCommerce.pay_connection!(as(world))
      |> MishkaCommerce.set_provider_mode(mode, as(world))

    world
  end

  defp owes(order, test?), do: %{id: order.id, total: order.total, test: test?}

  defp left(world), do: Amount.plain(Buyers.credit(known(world, :mara)))

  defp cancels(world, order),
    do: MishkaCommerce.cancel_order(order, %{end_reason: "Changed mind"}, as(world))

  describe "test money" do
    setup do
      %{bank: Provider.start()}
    end

    test "opens no attempt for a live order, and a live one none for a test order" do
      world = :live |> shop_in() |> sold(:mug, paid: false) |> mode(:test)
      assert {:error, sentence} = rest(world, owes(thing(world, :mug), false))
      assert sentence =~ "test"
      assert {:error, _sentence} = rest(world, Map.delete(owes(thing(world, :mug), false), :test))
      assert attempts(world) == []

      mode(world, :live)
      assert {:error, _sentence} = rest(world, owes(thing(world, :mug), true))
      assert attempts(world) == []
    end

    test "pays no live order, whoever opened it", %{bank: bank} do
      world = :live |> shop_in() |> sold(:mug, paid: false) |> mode(:test)
      {:ok, %{checkout: checkout}} = rest(world, owes(thing(world, :mug), true))
      %{provider_id: id} = Shop.paid(world, bank, checkout)
      drives(world)

      assert %{payment_state: :awaiting, paid: "0.00", step_key: "placed"} =
               plain(now(world, :mug))

      assert %{order_id: nil} = payment = row(world, id)
      assert {:error, sentence} = Pay.accept(payment, as(world))
      assert sentence =~ "test"
      assert %{payment_state: :awaiting, paid: "0.00"} = plain(now(world, :mug))
    end

    test "is not counted for a live order it is linked to" do
      world = :live |> shop_in() |> sold(:mug, paid: false)
      order = thing(world, :mug)
      payment = pay(world, order)
      assert %{payment_state: :paid} = now(world, :mug)
      Ash.Seed.update!(payment, %{key_set: :test}, tenant: site_id(world))

      assert {:ok, %{payment_state: :awaiting, paid: "0.00"}} =
               plain(Counting.count(order.id, site_id(world)))
    end

    test "is one thing, and real money for a test order waits for a person", %{bank: bank} do
      world = shop_in(:test)
      Shop.paid(world, bank, opened(world, %{costs: 5000, snapshot: snapshot(world)}))
      drives(world)
      assert [%{test: true} = order] = MishkaCommerce.list_orders!(as(world))

      dearer = %{owes(order, false) | total: usd(9000)}
      {:ok, %{checkout: checkout}} = world |> mode(:live) |> rest(dearer)
      %{provider_id: id} = Shop.paid(world, bank, checkout)
      drives(world)

      assert %{order_id: nil, needs: :no_order, given_back_at: nil} = row(world, id)
      assert id in Enum.map(needs_you(world), & &1.provider_id)
      assert {:error, _sentence} = Pay.accept(row(world, id), as(world))
      assert id in Enum.map(needs_you(world), & &1.provider_id)
      assert length(payments(world)) == 2
    end
  end

  describe "store credit" do
    setup do
      world = :live |> shop_in() |> customer(:mara, email: @mara) |> credit(:mara, 1000)
      %{world: world, id: thing(world, :mara).id}
    end

    @with_credit [email: @mara, credit: "10.00", total: "40.00"]

    test "is not spent by who only typed the email of its owner", %{world: world} do
      nobody = [customer_id: Ash.UUID.generate()] ++ @with_credit
      assert {:refuse, sentence} = by_hand(world, nobody)
      assert sentence =~ "store credit"
      assert left(world) == "10.00"
      assert MishkaCommerce.list_orders!(as(world)) == []
    end

    test "is spent by the customer the order names, also under the id they had before", context do
      %{world: world, id: id} = context
      world = customer(world, :old, email: "old@example.com")
      old = thing(world, :old).id
      mara = known(world, :mara)
      assert {:ok, _kept} = MishkaCommerce.merge_customer(mara, old, %{}, as(world))
      assert {:ok, %{customer_id: ^id}} = by_hand(world, [customer_id: old] ++ @with_credit)
      assert left(world) == "0.00"
    end

    test "comes back when an order it paid alone is cancelled", %{world: world, id: id} do
      facts = [customer_id: id, costs: "10.00", credit: "10.00", total: "0.00"]
      assert {:ok, %{payment_state: :paid} = order} = by_hand(world, facts)
      assert left(world) == "0.00"
      assert {:ok, %{state: :ended}} = cancels(world, order)
      assert left(world) == "10.00"
      assert {:error, _ended} = cancels(world, order)
      assert left(world) == "10.00"
    end

    test "comes back when it paid a part, once the money is back too", %{world: world, id: id} do
      assert {:ok, order} = by_hand(world, [customer_id: id] ++ @with_credit)
      payment = pay(world, order)
      assert {:error, _holds_money} = cancels(world, order)
      assert left(world) == "0.00"

      Ash.Seed.update!(payment, %{status: :refunded, amount_refunded: payment.amount},
        tenant: site_id(world)
      )

      assert {:ok, _ended} = cancels(world, order)
      assert left(world) == "10.00"
    end

    test "in a currency the store no longer has keeps no order, and the history says what to give",
         %{
           world: world,
           id: id
         } do
      facts = [customer_id: id, costs: "10.00", credit: "10.00", total: "0.00"]
      assert {:ok, order} = by_hand(world, facts)
      Ash.Seed.update!(profile(world), %{currency: "EUR", goal: nil}, tenant: site_id(world))
      assert {:ok, %{state: :ended}} = cancels(world, order)
      line = world |> thing(:sale, order) |> history(:sale) |> List.last()
      assert %{kind: :cancelled, facts: %{"credit" => credit}} = line
      assert %{"amount" => "10.00", "currency" => "USD"} = credit
    end

    test "comes back less what a refund returned as credit", %{world: world, id: id} do
      assert {:ok, order} = by_hand(world, [customer_id: id] ++ @with_credit)

      {:ok, _line} =
        Buyers.refund_as_credit(
          known(world, :mara),
          Amount.of("USD", 4),
          Ash.UUID.generate(),
          order.id
        )

      assert {:ok, _ended} = cancels(world, order)
      assert left(world) == "10.00"
    end
  end

  describe "a discount for one segment" do
    setup do
      world =
        :live
        |> shop_in()
        |> customer(:mara, email: @mara, tags: ["Studio"])
        |> segment(:studios, [{"tag", "has", "Studio"}])

      world = discount(world, :club, code: "CLUB", segment_id: thing(world, :studios).id)
      applied = price(world, "CLUB", by: :mara, cart: [costs: "50"])
      assert Amount.plain(applied.off) == "5.00"

      line = %{
        reference: "line",
        name: "Mug",
        quantity: 1,
        unit: "50.00",
        discount: "5.00",
        total: "45.00"
      }

      facts = [
        email: @mara,
        lines: [line],
        discount: "5.00",
        total: "45.00",
        discounts: applied
      ]

      %{world: world, facts: facts, id: thing(world, :mara).id}
    end

    test "is not for who only typed the email of one of them", %{world: world, facts: facts} do
      assert {:refuse, sentence} = by_hand(world, facts)
      assert sentence =~ "discount"
      assert MishkaCommerce.list_orders!(as(world)) == []
    end

    test "is for the customer the order names", %{world: world, facts: facts, id: id} do
      assert {:ok, %{discount: "5.00", customer_id: ^id}} =
               plain(by_hand(world, [customer_id: id] ++ facts))
    end
  end
end
