# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.SellerTest do
  @moduledoc "What a person of the store does to an order whose buyer has paid: money back, cancel, change, risk."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers, only: [customer: 3]
  import MishkaCommerce.Test.Catalogue, only: [live: 2, variant: 2]
  import MishkaCommerce.Test.Delivery, only: [pickup: 2, rate: 3, zone: 3]
  import MishkaCommerce.Test.Mail, only: [letters: 1, mails_go: 1]
  import MishkaCommerce.Test.Pay, only: [by_hand?: 0, connected: 3]
  import MishkaCommerce.Test.Sales
  import MishkaCommerce.Test.Shop, except: [orders: 1, paid: 3]
  import MishkaCommerce.Test.Stock, only: [assert_stock: 3, stocked: 3]

  alias AshOban.Test, as: Jobs
  alias MishkaCmsCore.Test.Text
  alias MishkaCommerce.{Events, Test}
  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Orders.{Changing, Counting, Making, NewForm, Order, Paying}
  alias MishkaCommerce.Test.{Orders, Provider, Shop}

  setup do
    world = shop() |> live(:mug) |> stocked(:mug, 5)
    Orders.real(world)
    %{world: world, bank: Provider.start()}
  end

  defp line(world, quantity) do
    %{id: id, product_id: product} = variant(world, :mug)

    %{
      reference: "one",
      name: "Mug",
      quantity: quantity,
      unit: "50.00",
      total: usd(5000 * quantity),
      product_id: product,
      variant_id: id
    }
  end

  defp waits(world, quantity \\ 1) do
    costs = usd(5000 * quantity)
    lines = [line(world, quantity)]
    sold(world, :sale, paid: false, lines: lines, items: costs, total: costs)
  end

  defp by_card(world, bank, quantity \\ 1) do
    world = waits(world, quantity)
    pays(world, bank, now(world, :sale))
    world
  end

  defp pays(world, bank, order, more \\ %{}) do
    {:ok, %{checkout: checkout}} = rest(world, %{id: order.id, total: order.total})
    %{provider_id: id} = Shop.paid(world, bank, checkout, more)
    drives(world)
    id
  end

  defp gives(world, press, more \\ %{}) do
    sale = thing(world, :sale)
    sale.id |> MishkaCommerce.give_order_money_back(press, more, as(world)) |> gone(world)
  end

  defp gone({:ok, _on_its_way}, world) do
    drives(world)
    {:ok, now(world, :sale)}
  end

  defp gone(refused, _world), do: refused

  defp cancels(world, why \\ "Out of clay") do
    sale = thing(world, :sale)
    sale.id |> MishkaCommerce.cancel_and_refund_order(%{why: why}, as(world)) |> gone(world)
  end

  defp changing(facts) do
    {:ok, asked} = Changing.builder(facts)
    asked
  end

  defp changes(world, quantity) do
    order = now(world, :sale)
    [line] = order.lines
    asked = changing(%{lines: [%{line_id: line.id, quantity: quantity}], seen: order.version})
    Changing.change(order, asked, as(world))
  end

  describe "money back" do
    test "a part goes back once, however often one press is sent", context do
      %{world: world, bank: bank} = context
      world = by_card(world, bank)
      assert {:ok, order} = gives(world, "a", %{amount: usd(2000)})
      assert %{payment_state: :partly_refunded, refunded: "20.00", state: :open} = plain(order)
      assert {:ok, %{refunded: "20.00"}} = plain(gives(world, "a", %{amount: usd(2000)}))
      assert {:error, _more_than_left} = gives(world, "b", %{amount: usd(3001)})
      assert {:ok, %{payment_state: :refunded, refunded: "50.00"}} = plain(gives(world, "c"))
      assert Provider.now(bank).over == 0
    end

    test "who may only read orders gives nothing back", %{world: world, bank: bank} do
      world = world |> by_card(bank) |> person(:clerk, ["admin:dashboard:commerce:order"])
      assert {:error, %Ash.Error.Forbidden{}} = gives(world, "a")
      assert {:error, %Ash.Error.Forbidden{}} = cancels(world)
      assert Money.zero?(now(world, :sale).refunded)
    end
  end

  describe "cancel and refund" do
    test "gives all of it back, ends the order and frees the shelf", context do
      %{world: world, bank: bank} = context
      world = by_card(world, bank)
      assert_stock(world, :mug, on_shelf: 5, held: 1, to_sell: 4)
      assert {:ok, %{state: :ended, end_reason: "Out of clay"} = order} = cancels(world)
      assert %{payment_state: :refunded, refunded: "50.00"} = plain(order)
      assert_stock(world, :mug, on_shelf: 5, held: 0, to_sell: 5)
    end

    test "stays as it is while the provider is down, and the same press ends it later", context do
      %{world: world, bank: bank} = context
      world = by_card(world, bank)
      Provider.set(bank, says: {"refunds", 402})
      assert {:error, _sentence} = cancels(world)
      assert %{state: :open} = now(world, :sale)
      Provider.set(bank, says: nil)
      assert {:ok, %{state: :ended, refunded: "50.00"}} = plain(cancels(world))
    end

    test "lets go of money that is only held on the card", %{world: world, bank: bank} do
      world = world |> setting("commerce.pay.capture_when_sent", true) |> by_card(bank)
      assert %{payment_state: :held} = now(world, :sale)
      assert {:ok, %{state: :ended, paid: "0.00"}} = plain(cancels(world))
      assert [%{"status" => "canceled"}] = Map.values(Provider.now(bank).payments)
      assert needs_you(world) == []
    end
  end

  describe "changing an order" do
    test "to less gives the difference back", %{world: world, bank: bank} do
      world = by_card(world, bank, 3)
      assert {:ok, changed} = changes(world, 1)
      assert %{order: order, trouble: nil} = changed
      assert %{total: "50.00"} = plain(order)
      drives(world)
      assert %{refunded: "100.00"} = plain(now(world, :sale))
      assert Money.equal?(changed.gave_back, usd(10_000))
      assert_stock(world, :mug, on_shelf: 5, held: 1, to_sell: 4)
      assert [%{quantity: 1, total: "50.00"}] = plain(now(world, :sale).lines)
      assert %{kind: :changed} = world |> history(:sale) |> Enum.find(&(&1.kind == :changed))
    end

    test "to more waits for the rest, and is not packed before it came", context do
      %{world: world, bank: bank} = context
      world = by_card(world, bank)
      assert {:ok, %{order: order}} = changes(world, 2)
      assert %{payment_state: :part_paid, total: "100.00", paid: "50.00"} = plain(order)
      assert {:error, _not_paid} = MishkaCommerce.move_order(order, "packed", as(world))

      assert [%{key: "stripe:card"} = way | _others] = Paying.ways(order, :link)
      assert {:ok, %{checkout: checkout}} = Paying.link(order, way.key, "https://shop.test/a")
      assert Money.equal?(checkout.total, Money.new(:USD, 50))
      Shop.paid(world, bank, checkout)
      drives(world)
      assert %{payment_state: :paid} = now(world, :sale)
    end

    test "to more than the shelf has is refused in words", %{world: world, bank: bank} do
      world = by_card(world, bank)
      assert {:refuse, "Only " <> _of_what} = changes(world, 6)
      assert %{total: "50.00"} = plain(now(world, :sale))
    end

    test "that somebody changed meanwhile is refused", %{world: world, bank: bank} do
      world = by_card(world, bank, 1)
      before = now(world, :sale)
      [line] = before.lines
      assert {:ok, _changed} = changes(world, 2)
      asked = changing(%{lines: [%{line_id: line.id, quantity: 3}], seen: before.version})
      assert {:error, error} = Changing.change(before, asked, as(world))
      assert Enum.join(refusal({:error, error}), " ") =~ "Somebody changed this order"
      assert %{total: "100.00"} = plain(now(world, :sale))
    end

    if by_hand?() do
      test "that waits for a transfer waits for the new sum", %{world: world} do
        world = world |> connected("offline", mode: :live) |> waits(2)
        {:ok, order} = Paying.by_hand(now(world, :sale), "offline:bank_transfer")
        assert %{payment_state: :awaiting, payment_way: "offline:bank_transfer"} = order
        assert {:ok, %{order: order, trouble: nil}} = changes(world, 1)
        assert Paying.waiting(order).amount == Decimal.new("50.00")
        assert needs_you(world) == []

        assert {:ok, %{payment_state: :paid, paid: "50.00"}} =
                 plain(Paying.came(order, as(world)))
      end
    end
  end

  describe "an order made by hand" do
    defp made(world, facts) do
      known = %{
        id: Ash.UUIDv7.generate(),
        email: "mara@example.com",
        sent: false,
        lines: [%{variant_id: variant(world, :mug).id, quantity: 2}]
      }

      {:ok, wanted} = Making.builder(Map.merge(known, facts))
      Making.make(wanted, as(world))
    end

    defp untaxable(world) do
      world
      |> switch("provider_tax", true)
      |> answer(Events.tax_before_calculate(), fn _payload -> {:refuse, "Not there."} end)
    end

    defp one(world),
      do: %{untaxed: true, lines: [%{variant_id: variant(world, :mug).id, quantity: 1}]}

    defp two(world, order), do: %{lines: [%{line_id: line_of(world, order).id, quantity: 2}]}

    defp line_of(world, order) do
      %{lines: [line]} = Ash.load!(order, :lines, tenant: site_id(world), authorize?: false)
      line
    end

    test "takes the shelf, and one press is one order", %{world: world} do
      id = Ash.UUIDv7.generate()
      assert {:ok, %{order: %{channel: :admin} = order}} = made(world, %{id: id})
      assert {:ok, %{order: %{id: ^id}}} = made(world, %{id: id})
      assert Money.equal?(order.total, Money.mult!(variant(world, :mug).price, 2))
      assert_stock(world, :mug, on_shelf: 5, held: 2, to_sell: 3)
    end

    test "whose tax nobody can work out is not made, and says it is the tax", %{world: world} do
      world = untaxable(world)
      assert {:untaxed, sentence} = made(world, %{})

      assert sentence ==
               "The tax could not be worked out, so nothing was done: choose “No tax on this order” under Tax, and it is made without."

      assert Ash.count!(Order, tenant: site_id(world), authorize?: false) == 0

      assert {:ok, %{order: order}} = made(world, one(world))
      assert %{tax_total: "0.00", total: price} = plain(order)
      assert Shapes.at(order.tax, :left_out)

      {:ok, two} = Changing.builder(two(world, order))
      assert {:ok, %{tax_total: "0.00", more: ^price}} = plain(Changing.bill(order, two))
    end

    test "whose tax was counted keeps its rate when a person says so", %{world: world} do
      {:ok, %{order: %{total: price} = order}} = made(world, one(world))
      total = Money.add!(price, usd(500))

      counted = %{
        tax: %{service: "provider_tax", ref: "taxcalc_1"},
        tax_total: usd(500),
        total: total
      }

      order = Ash.Seed.update!(order, counted, tenant: site_id(world))
      world |> line_of(order) |> Ash.Seed.update!(%{tax: usd(500)}, tenant: site_id(world))
      world = untaxable(world)

      {:ok, asked} = world |> two(order) |> Changing.builder()
      assert {:untaxed, sentence} = Changing.bill(order, asked)
      assert sentence =~ "choose “As this order was taxed” under Tax"

      {:ok, asked} = world |> two(order) |> Map.put(:taxed_as_before, true) |> Changing.builder()
      assert {:ok, bill} = Changing.bill(order, asked)
      assert Money.equal?(bill.tax_total, usd(1000)) and Money.equal?(bill.more, total)
      assert bill.tax["service"] == "provider_tax"
      refute Map.has_key?(bill.tax, "ref")

      same = %{lines: [%{line_id: line_of(world, order).id, quantity: 1}], taxed_as_before: true}
      {:ok, asked} = Changing.builder(same)
      assert {:ok, %{tax: %{"ref" => "taxcalc_1"}}} = Changing.bill(order, asked)
    end

    if by_hand?() do
      test "whose payment is in no book of the store says so in words", %{world: world} do
        world = connected(world, "offline", mode: :live)
        {:ok, %{order: order}} = made(world, %{pay: "offline:bank_transfer"})
        payment = Paying.waiting(order)
        Ash.Seed.update!(payment, %{provider_id: "elsewhere"}, tenant: site_id(world))
        assert {:error, "Nothing was changed: " <> _why} = Paying.came(order, as(world))
      end
    end

    if by_hand?() do
      test "that was handed over is done once its money comes, and only then", %{world: world} do
        world = connected(world, "offline", mode: :live)
        assert {:ok, %{order: order, trouble: nil}} = made(world, %{pay: "offline:bank_transfer"})
        assert %{payment_state: :awaiting, state: :open, step_key: "placed"} = order
        assert Enum.map(MishkaCommerce.Orders.path(order), & &1.key) == ~w(placed paid delivered)
        assert {:ok, order} = Paying.came(order, as(world))
        assert %{payment_state: :paid, state: :done, step_key: "delivered"} = order
        assert_stock(world, :mug, to_sell: 3)
      end
    end

    if by_hand?() do
      test "that is paid and handed over is delivered", %{world: world} do
        world = connected(world, "offline", mode: :live)
        facts = %{pay: "offline:bank_transfer", paid: true}
        assert {:ok, %{order: order, trouble: nil}} = made(world, facts)
        assert %{payment_state: :paid, state: :done, step_key: "delivered"} = order
      end
    end

    if by_hand?() do
      test "that was paid already never asks its buyer for the money", %{world: world} do
        world = connected(world, "offline", mode: :live)
        placed = [:mishka_cms, :commerce_orders, :placed]
        id = "mails between #{site_id(world)}"
        between = fn _event, _count, _about, _config -> mails_go(world) end
        :ok = :telemetry.attach(id, placed, between, nil)
        on_exit(fn -> :telemetry.detach(id) end)

        assert {:ok, %{trouble: nil}} =
                 made(world, %{pay: "offline:cash_on_delivery", paid: true})

        emails = world |> mails_go() |> letters() |> Enum.map(& &1.email)
        assert "confirm" in emails
        refute "wait" in emails

        :telemetry.detach(id)
        {:ok, %{order: %{id: waits}}} = made(world, %{pay: "offline:bank_transfer"})

        assert waits in for(
                 %{email: "wait"} = one <- world |> mails_go() |> letters(),
                 do: one.order_id
               )
      end
    end

    test "with a link has the page its buyer pays on", %{world: world} do
      facts = %{pay: "link", back: "https://shop.test/"}
      assert {:ok, %{url: "https://" <> _page, order: order}} = made(world, facts)
      assert %{payment_state: :awaiting} = order
    end

    test "is not made for a buyer the store blocked", %{world: world} do
      world = customer(world, :mara, email: "mara@example.com")
      buyer = Test.Buyers.known(world, :mara)
      {:ok, _blocked} = MishkaCommerce.block_customer(buyer, "Never pays", as(world))
      assert {:refuse, :buyer, sentence} = made(world, %{})
      assert sentence =~ "blocked"
      assert MishkaCommerce.list_orders!(as(world)) == []
    end

    test "of more than there is says how many there are", %{world: world} do
      facts = %{lines: [%{variant_id: variant(world, :mug).id, quantity: 9}]}
      assert {:refuse, :stock, sentence} = made(world, facts)
      assert Text.unmarked(sentence) =~ "Only 5 of"
    end
  end

  describe "the form of a new order" do
    @here %{send: :sent, name: "Mara", line1: "1 Main", city: "Portland", country: "US"}

    defp form(world, values) do
      known = %{variant_id: variant(world, :mug).id, quantity: 1, pay: "later"}
      Ash.create(NewForm, Map.merge(known, values), as(world))
    end

    defp fields({:error, %{errors: errors}}), do: Enum.map(errors, & &1.field)

    test "says a refusal at the field it is about", %{world: world} do
      world = world |> zone(:home, ["US"]) |> rate(:post, :home)
      assert fields(form(world, %{@here | country: "AQ"})) == [:country]
      assert fields(form(world, Map.take(@here, [:send]))) == [:line1]
      assert fields(form(world, Map.delete(@here, :country))) == [:country]
      assert fields(form(world, %{quantity: 9})) == [:quantity]
      assert fields(form(world, %{variant_id: Ash.UUID.generate()})) == [:variant_id]

      customer = customer(world, :mara, email: "mara@example.com")
      buyer = Test.Buyers.known(customer, :mara)
      {:ok, _blocked} = MishkaCommerce.block_customer(buyer, "Never pays", as(world))
      assert fields(form(world, %{email: "mara@example.com"})) == [:email]
      assert fields(form(untaxable(world), %{})) == [:tax]
      assert MishkaCommerce.list_orders!(as(world)) == []
    end

    test "sends what is to be sent, though a pickup costs nothing", %{world: world} do
      world = pickup(world, :studio)
      assert fields(form(world, @here)) == [:country]

      world = world |> zone(:home, ["US"]) |> rate(:post, :home)
      assert {:ok, %{order_id: id}} = form(world, @here)
      order = MishkaCommerce.get_order!(id, as(world))
      assert Shapes.at(order.delivery, :kind) == "rate"
      assert plain(order).delivery_price == "6.00"
    end
  end

  describe "the risk of a payment" do
    defp risky(level),
      do: %{"latest_charge" => %{"id" => "ch_1", "outcome" => %{"risk_level" => level}}}

    test "that is high holds the order until somebody releases it", context do
      %{world: world, bank: bank} = context
      world = waits(world)
      pays(world, bank, now(world, :sale), risky("highest"))

      assert %{state: :on_hold, held_for: :risk, risk: :highest} =
               order = now(world, :sale)

      assert {:ok, %{state: :open} = order} = MishkaCommerce.release_order(order, as(world))
      assert {:ok, %{state: :open}} = Counting.count(order.id, site_id(world))
    end

    test "that is elevated is only marked", %{world: world, bank: bank} do
      world = waits(world)
      pays(world, bank, now(world, :sale), risky("elevated"))
      assert %{state: :open, risk: :elevated, risk_answered_at: nil} = now(world, :sale)
    end
  end

  describe "an order nobody pays" do
    defp overdue(world) do
      past = DateTime.add(DateTime.utc_now(), -1, :hour)
      Ash.Seed.update!(now(world, :sale), %{unpaid_until: past}, tenant: site_id(world))

      assert %{failure: 0, discard: 0} =
               Jobs.schedule_and_run_triggers({Order, :end_unpaid})

      now(world, :sale)
    end

    test "is ended after the days of the store, and its units are for sale again", context do
      world = waits(context.world)
      assert %{unpaid_until: %DateTime{}} = now(world, :sale)
      assert %{state: :ended} = overdue(world)
      assert_stock(world, :mug, on_shelf: 5, held: 0, to_sell: 5)
      assert %{by: :system, facts: %{"what" => "unpaid"}} = world |> history(:sale) |> List.last()
    end

    test "is found at the start of the node for the count in the menu", %{world: world} do
      world = sold(world, :sale)
      assert %{failure: 0, discard: 0} = Jobs.schedule_and_run_triggers({Order, :count_to_ship})
      assert %{state: :open} = now(world, :sale)
    end

    test "stays when it was paid or put on hold", %{world: world} do
      world = waits(world)
      {:ok, _held} = MishkaCommerce.hold_order(now(world, :sale), "She calls back", as(world))
      assert %{state: :on_hold} = overdue(world)
    end

    test "waits for ever in a store that wants that", %{world: world} do
      world = world |> setting("commerce.pay.keep_stock_unpaid", false) |> waits()
      assert %{unpaid_until: nil} = now(world, :sale)
    end
  end
end
