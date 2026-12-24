# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.SettlingTest do
  @moduledoc "The money of a return: how much, by which way, once, and never more than was paid."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers, only: [customer: 3, credit: 3, known: 2]
  import MishkaCommerce.Test.Catalogue, only: [live: 2]
  import MishkaCommerce.Test.Parcels
  import MishkaCommerce.Test.Returns
  import MishkaCommerce.Test.Sales
  import MishkaCommerce.Test.Shop, only: [drives: 1, rest: 2, shop: 0]
  import MishkaCommerce.Test.Stock, only: [assert_stock: 3, stocked: 3]

  alias AshOban.Test, as: Jobs
  alias MishkaCommerce.{Amount, Buyers, Events}
  alias MishkaCommerce.Orders.GivingBack
  alias MishkaCommerce.Returns.{CreditNote, Return}
  alias MishkaCommerce.Test.{Orders, Provider, Shop}

  @mara "mara@example.com"

  setup do
    world = shop() |> live(:mug) |> stocked(:mug, 9) |> customer(:mara, email: @mara)
    Orders.real(world)
    %{world: world, bank: Provider.start()}
  end

  defp paid(world, bank, facts \\ []) do
    world = bought(world, :order, [mug: 3], [paid: false] ++ facts)
    pays(world, bank, now(world, :order))
    arrives(world, :order)
  end

  defp pays(world, bank, order) do
    {:ok, %{checkout: checkout}} = rest(world, %{id: order.id, total: order.total})
    Shop.paid(world, bank, checkout, %{})
    drives(world)
  end

  defp back(world, pieces, facts \\ []) do
    world
    |> buyer_asks(:back, :order, pieces, facts)
    |> assert_ok()
    |> does_return(:approve, :back)
    |> does_return(:receive, :back)
    |> assert_ok()
  end

  defp left(world), do: world |> now(:order) |> GivingBack.left() |> Amount.plain()
  defp on_account(world), do: world |> known(:mara) |> Buyers.credit() |> Amount.plain()

  defp notes(world) do
    for note <- Ash.read!(CreditNote, tenant: site_id(world), authorize?: false),
        do: {note.kind, Amount.plain(note.amount), note.number}
  end

  describe "money" do
    test "goes back once for the pieces, with a credit note and the shelf", context do
      %{world: world, bank: bank} = context

      world =
        world
        |> paid(bank)
        |> back(mug: 2)
        |> assert_stock(:mug, on_shelf: 8)
        |> hear(Events.refund_sent())
        |> settles(:back)
        |> assert_ok()
        |> assert_told(Events.refund_sent())
        |> assert_return(:back, state: :settled, given: "20.00")
        |> settles(:back)
        |> assert_ok()

      drives(world)
      assert %{refunded: "20.00", payment_state: :partly_refunded} = plain(now(world, :order))
      assert left(world) == "10.00"
      assert [{:money, "20.00", "CN-1001"}] = notes(world)
      assert [%{amount: _money}] = returned(world, :back).credit_notes
      assert Provider.now(bank).over == 0
    end

    test "is less the postage the buyer pays, and more when the store was at fault", context do
      %{world: world, bank: bank} = context

      world =
        world
        |> setting("commerce.returns.buyer_pays", true)
        |> setting("commerce.returns.cost", 4)
        |> paid(bank, delivery_price: "6.00", total: "36.00")
        |> back(mug: 1)
        |> settles(:back)
        |> assert_return(:back, given: "6.00", postage: "4.00")
        |> back([mug: 1], reason: "damaged")
        |> settles(:back)
        |> assert_return(:back, given: "16.00", postage: nil)

      world
      |> back([mug: 1], reason: "faulty")
      |> assert_return(:back, delivery_back: "0.00")
    end

    test "is never more than is left of what was paid", %{world: world, bank: bank} do
      world = world |> paid(bank) |> back(mug: 3)
      order = thing(world, :order)

      {:ok, _part} =
        MishkaCommerce.give_order_money_back(order.id, "a", %{amount: usd(25)}, as(world))

      drives(world)

      world = world |> settles(:back) |> assert_return(:back, state: :settled, given: "5.00")
      drives(world)
      assert %{refunded: "30.00"} = plain(now(world, :order))
      assert Provider.now(bank).over == 0
    end

    test "that a provider refuses leaves the return to be settled again", context do
      %{world: world, bank: bank} = context
      world = world |> paid(bank) |> back(mug: 1)
      Provider.set(bank, says: {"refunds", 402})

      world =
        world |> settles(:back) |> assert_refused() |> assert_return(:back, state: :received)

      assert returned(world, :back).trouble
      Provider.set(bank, says: nil)

      world
      |> settles(:back)
      |> assert_return(:back, state: :settled, given: "10.00", trouble: nil)
    end

    test "that got no answer is gone on with by the job, once", %{world: world, bank: bank} do
      world = world |> paid(bank) |> back(mug: 1)
      Provider.set(bank, says: {"refunds", 500})

      world =
        world |> settles(:back) |> assert_refused() |> assert_return(:back, state: :settling)

      Provider.set(bank, says: nil)

      world
      |> returned(:back)
      |> Ash.Seed.update!(%{settling_at: returned(world, :back).settling_at})

      Jobs.schedule_and_run_triggers({Return, :go_on}, drain_queues?: true)
      assert returned(world, :back).state in [:settling, :settled]
      world = world |> settles(:back) |> assert_return(:back, state: :settled, given: "10.00")
      drives(world)
      assert %{refunded: "10.00"} = plain(now(world, :order))
      assert Provider.now(bank).over == 0
    end
  end

  test "an order whose return got store credit can still be canceled for its other pieces",
       context do
    %{world: world, bank: bank} = context
    world = bought(world, :order, [mug: 2], paid: false)
    pays(world, bank, now(world, :order))

    world =
      world
      |> packs(:box, :order, pieces: [mug: 1])
      |> does(:hand_over, :box)
      |> does(:arrive, :box)
      |> back([mug: 1], wants: :credit)
      |> settles(:back)
      |> assert_return(:back, given: "10.00")

    order = thing(world, :order)
    {:ok, _ended} = MishkaCommerce.cancel_and_refund_order(order.id, as(world))
    drives(world)
    assert %{state: :ended, refunded: "10.00"} = plain(now(world, :order))
    assert on_account(world) == "10.00"
  end

  describe "store credit" do
    test "is on the account at once, and the money of it never goes back too", context do
      %{world: world, bank: bank} = context

      world =
        world
        |> paid(bank)
        |> back([mug: 2], wants: :credit)
        |> settles(:back)
        |> assert_return(:back, state: :settled, given: "20.00")

      assert on_account(world) == "20.00"
      assert left(world) == "10.00"
      assert [{:credit, "20.00", _number}] = notes(world)

      order = thing(world, :order)
      refused = MishkaCommerce.give_order_money_back(order.id, "a", %{amount: usd(11)}, as(world))
      assert {:error, _only_ten_is_left} = refused
      assert %{refunded: "0.00"} = plain(now(world, :order))
    end

    test "that paid the order is store credit again, also when they want money", context do
      %{world: world, bank: bank} = context

      world =
        world
        |> credit(:mara, "12.00")
        |> paid(bank, credit: "12.00", total: "18.00", customer_id: known(world, :mara).id)
        |> back(mug: 3)
        |> settles(:back)
        |> assert_return(:back, given: "30.00")

      drives(world)
      assert on_account(world) == "12.00"
      assert %{refunded: "18.00"} = plain(now(world, :order))
    end
  end

  describe "another one" do
    test "is a new order that costs nothing, and can be taken back before it leaves", context do
      %{world: world, bank: bank} = context

      world =
        world
        |> paid(bank)
        |> back([mug: 1], wants: :another)
        |> settles(:back)
        |> assert_ok()
        |> settles(:back)
        |> assert_ok()

      %{replacement_id: id} = returned(world, :back)
      other = now(world, %{id: id})
      assert %{total: "0.00", lines: [%{quantity: 1}]} = plain(other)
      assert left(world) == "30.00"
      assert notes(world) == []

      assert {:ok, %{state: :received}} =
               MishkaCommerce.take_back_another(thing(world, :back).id, as(world))

      assert %{state: :ended} = now(world, %{id: id})
      world = settles(world, :back)
      assert %{replacement_id: new} = returned(world, :back)
      assert new != id
      world |> thing(:other, now(world, %{id: new})) |> arrives(:other)
      assert {:error, _left} = MishkaCommerce.take_back_another(thing(world, :back).id, as(world))
    end
  end

  defp usd(amount), do: Amount.of("USD", amount)
end
