# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0
defmodule MishkaCommerce.Stock.ShelfTest do
  use MishkaCommerce.Test.Case, async: true

  import ExUnit.CaptureLog
  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Stock

  require Ash.Query

  @numbers [:on_shelf, :held, :to_sell, :state, :coming, :waiting, :lasts, :is_set]

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Amount
  alias MishkaCommerce.{Events, Stock, Test}
  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerce.Stock.{Batch, Location, Shelf, StockMove}
  alias MishkaCommerce.Test.World

  defp shop,
    do: world() |> store(:kiln) |> live(:mug) |> live(:whisk) |> person(:keeper, :packer)

  defp change(world, product, facts),
    do: MishkaCommerce.change_stock(shelf(world, product), Map.new(facts), as(world))

  defp changes(world, product, facts, opts \\ []),
    do: act(world, "changes the stock", &change(&1, product, facts), opts)

  defp log(world, args \\ %{}) do
    world
    |> as()
    |> then(&MishkaCommerce.list_stock_moves!(args, &1))
    |> Enum.map(&{&1.kind, &1.quantity, &1.before, &1.after, &1.note})
  end

  defp moves(world, wanted?),
    do: world |> as() |> MishkaCommerce.list_stock_moves!() |> Enum.filter(wanted?)

  defp group(world), do: elem(world.last, 1).__metadata__.group_id

  defp undoes(world, group_id) do
    act(world, "undoes it", fn world ->
      world
      |> as()
      |> MishkaCommerce.list_stock_moves!()
      |> Enum.find(&(&1.group_id == group_id))
      |> MishkaCommerce.undo_stock_move(as(world))
    end)
  end

  describe "by hand" do
    test "each change is a line with who, why and the number before and after" do
      world =
        shop()
        |> changes(:mug, units: 12, kind: :received, note: "Kiln firing 48")
        |> assert_ok()
        |> assert_told(Events.stock_moved())
        |> changes(:mug, way: :take, units: 2, kind: :damaged)
        |> changes(:mug, way: :set, units: 9)
        |> assert_stock(:mug, on_shelf: 9, to_sell: 9)
        |> assert_adds_up()

      assert log(world) == [
               {:counted, -1, 10, 9, nil},
               {:damaged, -2, 12, 10, nil},
               {:received, 12, 0, 12, "Kiln firing 48"}
             ]

      [%{actor_id: actor_id} | _older] = MishkaCommerce.list_stock_moves!(as(world))
      assert actor_id == person(world).id
    end

    test "what a buyer holds can't go, and a count knows it" do
      shop()
      |> stocked(:mug, 5)
      |> tap(&hold(&1, :ana, mug: 3))
      |> changes(:mug, way: :take, units: 3)
      |> assert_refused("Only 2 can go")
      |> changes(:mug, way: :set, units: 0)
      |> assert_ok()
      |> assert_stock(:mug, on_shelf: 3, held: 3, to_sell: 0)
      |> assert_adds_up()
    end

    test "a refusal says why no more can go: held, or not there" do
      world = shop() |> stocked(:mug, 5)

      world
      |> changes(:mug, way: :take, units: 6)
      |> assert_refused("Only 5 on the shelf")
      |> tap(&hold(&1, :ana, mug: 1))
      |> changes(:mug, way: :take, units: 5)
      |> assert_refused("Only 4 can go: open orders hold 1 more.")
      |> tap(&hold(&1, :ana, mug: 5))
      |> changes(:mug, way: :take, units: 1)
      |> assert_refused("Open orders hold all")

      world |> changes(:whisk, way: :take, units: 1) |> assert_refused("Nothing is on the shelf")
    end

    test "a count of one place is of that place alone, and one of none is of all together" do
      world = shop() |> stocked(:mug, 6) |> place(:room)
      room = World.thing(world, :room).id

      {:ok, _moved} =
        MishkaCommerce.move_stock(shelf(world, :mug), shop(world).id, room, 4, as(world))

      world
      |> changes(:mug, way: :set, units: 3, seen: 4, location_id: room)
      |> assert_ok()
      |> assert_stock(:mug, on_shelf: 5)
      |> changes(:mug, way: :set, units: 3, location_id: room)
      |> assert_refused("the number it has")
      |> changes(:mug, way: :set, units: 2, seen: 4, location_id: room)
      |> assert_refused("it is 3 now")
      |> changes(:mug, way: :set, units: 4)
      |> assert_ok()
      |> assert_stock(:mug, on_shelf: 4)
      |> assert_adds_up()
    end

    test "nothing counted of what was sold ahead brings no units" do
      ahead = [
        sold_out_way: :pre_order,
        pre_order_ship_by: Date.add(Date.utc_today(), 30),
        pre_order_cap: 9
      ]

      world = shop() |> live(:pot, ahead) |> stocked(:pot, 1)
      {:ok, _taken} = take(world, :ana, pot: 4)

      world
      |> changes(:pot, way: :set, units: 0, seen: 0)
      |> assert_refused("the number it has")
      |> assert_stock(:pot, on_shelf: 1, to_sell: 0)
      |> assert_adds_up()
    end

    test "nothing, a number that is there already and too many are refused" do
      world = shop() |> stocked(:mug, 5)

      for {facts, sentence} <- [
            {[units: 0], "at least 1"},
            {[way: :set, units: 5], "the number it has"},
            {[units: 99_999], "99,999 units at most"},
            {[units: 100_000], "less than or equal to 99999"}
          ],
          do: world |> changes(:mug, facts) |> assert_refused(sentence)
    end

    test "is called by the main language of its store, in one store and over all of them" do
      texts = [%{language: "en", name: "Tea caddy"}, %{language: "ja", name: "棗"}]
      world = world() |> store(:tea, languages: ["ja", "en"]) |> live(:caddy, texts: texts)
      only = world |> store(:kiln) |> live(:pot, texts: [%{language: "en", name: "Pot"}])
      %{id: caddy} = shelf(store(only, :tea), :caddy)
      %{id: pot} = shelf(store(only, :kiln), :pot)

      own =
        Ash.get!(Shelf, caddy, [
          {:load, [:name, :known_as]} | as(person(store(only, :tea), :owner))
        ])

      assert own.name == "棗"
      assert own.known_as =~ "棗"

      master = as(person(only, :master))[:actor]

      names =
        Shelf
        |> Ash.Query.for_read(:master_list, %{}, actor: master)
        |> Ash.Query.filter(id in ^[caddy, pot])
        |> Ash.Query.load(:name)
        |> Ash.Query.sort(name: :asc)
        |> Ash.read!()

      assert Enum.map(names, & &1.name) == ["Pot", "棗"]
    end

    test "a set and a product nobody counts have no stock of their own" do
      world = shop() |> live(:box, parts: [mug: 1]) |> live(:lesson, count_stock: false)

      world
      |> changes(:box, units: 1)
      |> assert_refused("stock of its parts")
      |> changes(:lesson, units: 1)
      |> assert_refused("is not counted")
    end

    test "a move between places keeps the total and is one line of the log" do
      world = shop() |> stocked(:mug, 5) |> place(:back)
      %{id: from} = shop(world)
      %{id: to} = thing(world, :back)

      move = fn world, units ->
        act(world, "moves", fn world ->
          MishkaCommerce.move_stock(shelf(world, :mug), from, to, units, as(world))
        end)
      end

      world =
        world
        |> move.(4)
        |> assert_ok()
        |> assert_stock(:mug, on_shelf: 5, to_sell: 5)
        |> move.(2)
        |> assert_refused("holds 1 of it")
        |> assert_adds_up()

      assert [{:moved_out, -4, 5, 1, nil}, {:start, 5, 0, 5, nil}] = log(world)

      world
      |> act("moves to where it is", fn world ->
        MishkaCommerce.move_stock(shelf(world, :mug), from, from, 1, as(world))
      end)
      |> assert_refused("another place")
    end

    test "it is undone once, and not when the units are sold by then" do
      world = shop() |> changes(:mug, units: 4, kind: :received)
      group_id = group(world)

      world
      |> undoes(group_id)
      |> assert_ok()
      |> assert_stock(:mug, on_shelf: 0)
      |> undoes(group_id)
      |> assert_refused("undone already")
      |> assert_adds_up()

      world = shop() |> changes(:mug, units: 4, kind: :received)
      hold(world, :ana, mug: 1)

      world
      |> undoes(group(world))
      |> assert_refused("sold or held by now")
      |> assert_stock(:mug, on_shelf: 4)
    end
  end

  describe "a day" do
    test "is the day of the store, in a batch, on its card and in the note of a count" do
      for zone <- ["Pacific/Kiritimati", "Pacific/Pago_Pago"] do
        today = zone |> DateTime.now!() |> DateTime.to_date()

        world =
          world() |> store(:island, time_zone: zone) |> live(:mug) |> person(:keeper, :packer)

        {:ok, batch} =
          MishkaCommerce.expect_batch(
            %{
              name: "Firing",
              arrives_in: 3,
              lines: [%{variant_id: shelf(world, :mug).id, quantity: 1}]
            },
            as(world)
          )

        assert {zone, batch.expected_on} == {zone, Date.add(today, 3)}
        assert %{due_in: 3} = Ash.load!(batch, :due_in, as(world))

        assert {:ok, _group} =
                 Stock.count([%{id: shelf(world, :mug).id, units: 2, seen: 0}], as(world))

        assert [{:counted, 2, 0, 2, note}] = log(world)
        assert note == "Shelf count of #{Localized.date(today)}"
      end
    end
  end

  describe "a count of the shelf" do
    defp counts(world, rows) do
      act(world, "counts", fn world ->
        rows =
          for {product, {units, seen}} <- rows,
              do: %{id: variant(world, product).id, units: units, seen: seen}

        Stock.count(rows, as(world))
      end)
    end

    test "corrects every variant in one go, and is undone in one" do
      world =
        shop()
        |> stocked(:mug, 5)
        |> counts(mug: {3, 5}, whisk: {2, 0})
        |> assert_ok()
        |> assert_stock(:mug, on_shelf: 3)
        |> assert_stock(:whisk, on_shelf: 2)

      {:ok, group_id} = world.last

      world
      |> undoes(group_id)
      |> assert_ok()
      |> assert_stock(:mug, on_shelf: 5)
      |> assert_stock(:whisk, on_shelf: 0)
      |> assert_adds_up()
    end

    test "saves none of it when a unit was sold meanwhile, and says which row" do
      world = shop() |> stocked(:mug, 5) |> tap(&hold(&1, :ana, mug: 1))
      world = counts(world, whisk: {2, 0}, mug: {3, 5})
      mug = variant(world, :mug).id

      assert {:error, %{errors: [%{path: [^mug]}]}} = world.last

      world
      |> assert_refused("it is 4 now")
      |> assert_stock(:whisk, on_shelf: 0)
    end

    test "asks the plugins once about all of it" do
      test = self()

      shop()
      |> answer(Events.stock_before_move(), fn %{move: move} = payload ->
        send(test, {:asked, move.kind, length(move.variant_ids)})
        {:ok, payload}
      end)
      |> counts(mug: {3, 0}, whisk: {2, 0})
      |> assert_ok()

      assert_received {:asked, :counted, 2}
      refute_received {:asked, _kind, _many}
    end
  end

  describe "a plugin asked before stock moves" do
    test "stops it with its sentence" do
      shop()
      |> answer(Events.stock_before_move(), fn %{move: %{units: units}} when units > 3 ->
        {:refuse, "The bin is full."}
      end)
      |> assert_unchanged(&changes(&1, :mug, units: 4))
      |> assert_refused("The bin is full.")
      |> refute_told(Events.stock_moved())
      |> assert_stock(:mug, on_shelf: 0)
    end

    test "and one that raises stops it too" do
      log =
        capture_log(fn ->
          shop()
          |> answer(Events.stock_before_move(), fn _payload -> raise "of pallet 4711" end)
          |> changes(:mug, units: 4)
          |> assert_refused("stopped with an error")
          |> assert_stock(:mug, on_shelf: 0)
        end)

      refute log =~ "pallet 4711"
    end
  end

  describe "a batch" do
    defp expects(world, facts) do
      act(world, "expects a batch", fn world ->
        facts
        |> Map.new()
        |> Map.put(:lines, lines(world, facts[:lines]))
        |> MishkaCommerce.expect_batch(as(world))
      end)
    end

    defp receives(world) do
      act(world, "receives it", fn world ->
        [batch | _more] = MishkaCommerce.list_batches!(as(world))
        MishkaCommerce.receive_batch(batch, as(world))
      end)
    end

    test "is on its way until it is received, once, and may be taken back" do
      world =
        shop()
        |> expects(name: "Firing 48", arrives_in: 2, lines: [mug: 6, whisk: 2])
        |> assert_ok()
        |> assert_stock(:mug, coming: 6, on_shelf: 0)

      {:ok, batch} = world.last
      assert batch.expected_on == batch.site_id |> TimeZones.today() |> Date.add(2)

      world =
        world
        |> receives()
        |> assert_ok()
        |> assert_stock(:mug, coming: 0, on_shelf: 6)
        |> assert_stock(:whisk, on_shelf: 2)
        |> assert_adds_up()

      assert {:received, 6, 0, 6, "Firing 48"} in log(world)

      world
      |> act("receives it again", &MishkaCommerce.receive_batch(batch, as(&1)))
      |> assert_refused()
      |> assert_stock(:mug, on_shelf: 6)
      |> act("takes it back", fn world ->
        received = MishkaCommerce.get_batch!(batch.id, as(world))
        MishkaCommerce.undo_receive_batch(received, as(world))
      end)
      |> assert_ok()
      |> assert_stock(:mug, coming: 6, on_shelf: 0)
      |> assert_adds_up()
    end

    test "names each variant once, with units, and no set" do
      world = live(shop(), :box, parts: [mug: 1])

      for {lines, sentence} <- [
            {[mug: 1, mug: 2], "twice"},
            {[box: 1], "is a set"},
            {[mug: 0], "from 1 to 9,999"},
            {[], "is required"}
          ],
          do: world |> expects(name: "Firing", lines: lines) |> assert_refused(sentence)
    end
  end

  describe "a variant that runs low" do
    defp then_the_clock(world), do: act(world, "the clock", &run_jobs/1)

    test "is told of once a crossing, and again after it came back" do
      ran_low = Events.stock_ran_low()
      came_back = Events.stock_came_back()

      shop()
      |> hear(ran_low)
      |> hear(came_back)
      |> changes(:mug, units: 9)
      |> then_the_clock()
      |> assert_told(came_back, &(&1.state == :in_stock))
      |> changes(:mug, way: :take, units: 4)
      |> then_the_clock()
      |> assert_told(ran_low, &(&1.state == :low))
      |> then_the_clock()
      |> refute_told(ran_low)
      |> changes(:mug, way: :take, units: 5)
      |> then_the_clock()
      |> refute_told(ran_low)
      |> changes(:mug, units: 9)
      |> then_the_clock()
      |> assert_told(came_back)
      |> changes(:mug, way: :set, units: 0)
      |> then_the_clock()
      |> assert_told(ran_low, &(&1.state == :sold_out))
    end

    test "not for a checkout that may end with nothing, but for an order" do
      ran_low = Events.stock_ran_low()

      shop()
      |> stocked(:mug, 9)
      |> run_jobs()
      |> act("starts a checkout", &hold(&1, :ana, mug: 8))
      |> then_the_clock()
      |> refute_told(ran_low)
      |> act("pays", &take(&1, :ana, mug: 8))
      |> then_the_clock()
      |> assert_told(ran_low)
    end

    test "from the number the seller chose, and says it in telemetry" do
      event = [:mishka_cms, :commerce_stock, :crossed]
      ref = :telemetry_test.attach_event_handlers(self(), [event])
      on_exit(fn -> :telemetry.detach(ref) end)

      world = shop() |> stocked(:mug, 9) |> run_jobs()
      %{id: id} = variant(world, :mug)

      world =
        world
        |> act("sets low from", &MishkaCommerce.set_low_from(shelf(&1, :mug), 20, as(&1)))
        |> assert_ok()
        |> run_jobs()
        |> assert_stock(:mug, state: :low)

      assert_received {^event, ^ref, %{units: 9}, %{variant_id: ^id, from: :in_stock, to: :low}}

      world
      |> act("a wrong one", &MishkaCommerce.set_low_from(shelf(&1, :mug), 1000, as(&1)))
      |> assert_refused("from 0 to 999")
    end
  end

  describe "a hand-made request" do
    test "names no group, so it can't join one of a sale and undo that" do
      world = shop() |> stocked(:mug, 5) |> tap(&hold(&1, :ana, mug: 2))
      take(world, :ana, mug: 2)
      {:ok, [%{group_id: sale} = sold]} = ship(world, :ana, :box, mug: 2)

      asked = %{"units" => 1, "group_id" => sale, "stock_group_id" => sale}

      changeset =
        Ash.Changeset.for_update(shelf(world, :mug), :change_stock, asked, as(world))

      refute changeset.valid?

      world =
        world
        |> changes(:mug, units: 1)
        |> act("undoes the sale", &MishkaCommerce.undo_stock_move(sold, as(&1)))
        |> assert_refused("undone where it was made")
        |> assert_stock(:mug, on_shelf: 4)

      assert [_the_sale] = moves(world, &(&1.group_id == sale))
      assert_adds_up(world)
    end

    test "undoes no batch, no return, no undo and nothing of a mended number" do
      world = shop() |> stocked(:mug, 5)

      {:ok, [returned]} =
        Stock.put_back(lines(world, mug: 1), site_id(world), source: {"return", "r"})

      line = %{variant_id: variant(world, :mug).id, quantity: 2}
      batch = MishkaCommerce.expect_batch!(%{name: "Firing", lines: [line]}, as(world))
      MishkaCommerce.receive_batch!(batch, as(world))

      world = changes(world, :mug, units: 1)
      world = undoes(world, group(world))

      for move <- [returned | moves(world, &(&1.source_type == "batch" or &1.undoes_id))] do
        world
        |> act("undoes", &MishkaCommerce.undo_stock_move(move, as(&1)))
        |> assert_refused("undone where it was made")
      end

      world |> assert_stock(:mug, on_shelf: 8) |> assert_adds_up()
    end

    test "names no place of another store, and none that was taken away" do
      world = shop() |> stocked(:mug, 5)
      other = shop(store(world, :tea))
      closed = world |> place(:old) |> thing(:old)
      MishkaCommerce.remove_place!(closed, tenant: site_id(world), authorize?: false)
      %{id: here} = shop(world)
      line = %{variant_id: variant(world, :mug).id, quantity: 2}

      for %{id: id} <- [other, closed] do
        world
        |> changes(:mug, units: 1, location_id: id)
        |> assert_refused("no place of the store")
        |> act("moves", &MishkaCommerce.move_stock(shelf(&1, :mug), here, id, 1, as(&1)))
        |> assert_refused("no place of the store")
        |> act("expects", fn world ->
          facts = %{name: "Firing", lines: [line], location_id: id}
          MishkaCommerce.expect_batch(facts, as(world))
        end)
        |> assert_refused("no place of this store")
      end
    end

    test "has nothing of a store to choose that is not theirs" do
      for {resource, action} <- [
            {Shelf, :change_stock},
            {StockMove, :undo},
            {Batch, :receive},
            {Location, :create}
          ] do
        action = Ash.Resource.Info.action(resource, action)
        given = action.accept ++ Enum.map(action.arguments, & &1.name)

        assert given --
                 (given -- [:site_id, :group_id, :state, :actor_id, :source_id, :main, :active]) ==
                 []
      end
    end
  end

  test "the list costs as many queries for eight variants as for one" do
    read =
      &act(&1, "reads", fn w -> {:ok, MishkaCommerce.list_stock!(as(w) ++ [load: @numbers])} end)

    cost = fn world ->
      world |> person(:keeper, :packer) |> then(&Test.queries(fn -> read.(&1) end))
    end

    one = world() |> store(:kiln) |> live(:mug)
    assert {%{last: {:ok, [_only]}}, queries} = cost.(one)

    many = Enum.reduce([:a, :b, :c, :d, :e, :f, :g], one, &live(&2, &1))
    assert {%{last: {:ok, eight}}, ^queries} = cost.(many)
    assert length(eight) == 8
  end

  describe "what a variant costs" do
    test "is read, filtered and sorted by nobody who keeps the shelf alone" do
      world =
        world() |> store(:kiln) |> live(:mug, variants: [%{price: 2000, cost: 700}])

      read = &MishkaCommerce.list_stock!(as(person(world, :who, &1)))

      assert [%{cost: %Ash.ForbiddenField{}}] = read.(["admin:dashboard:commerce:stock"])

      assert [%{cost: cost}] =
               read.(["admin:dashboard:commerce:stock", "admin:dashboard:commerce:catalogue"])

      assert cost == Amount.of("USD", 7)

      keeper = person(world, :keeper, :packer)
      query = Ash.Query.for_read(Shelf, :list, %{}, as(keeper))

      assert {:error, _refused} =
               query |> Ash.Query.filter_input(%{cost: %{is_nil: false}}) |> Ash.read()

      assert {:error, _refused} = query |> Ash.Query.sort_input("cost") |> Ash.read()
    end
  end

  describe "who" do
    test "keeps the products sees the stock and changes none of it" do
      world =
        shop() |> stocked(:mug, 3) |> person(:writer, ["admin:dashboard:commerce:catalogue"])

      assert [%{on_shelf: 3}, _whisk] =
               as(world)
               |> Keyword.put(:load, [:on_shelf])
               |> MishkaCommerce.list_stock!()
               |> Enum.sort_by(&(-&1.on_shelf))

      assert [_start] = MishkaCommerce.list_stock_moves!(as(world))
      assert [_shop] = MishkaCommerce.list_places!(as(world))

      world
      |> changes(:mug, units: 1)
      |> assert_forbidden()
      |> act("sets low", &MishkaCommerce.set_low_from(shelf(&1, :mug), 1, as(&1)))
      |> assert_forbidden()
      |> act("adds a place", &MishkaCommerce.add_place(%{name: "Stall"}, as(&1)))
      |> assert_forbidden()
      |> act("expects", fn world ->
        MishkaCommerce.expect_batch(%{name: "x", lines: lines(world, mug: 1)}, as(world))
      end)
      |> assert_forbidden()
    end

    test "holds neither sees nothing of it" do
      world = shop() |> stocked(:mug, 3) |> person(:nobody)

      assert {:ok, []} = MishkaCommerce.list_stock(as(world))
      assert {:ok, []} = MishkaCommerce.list_stock_moves(as(world))
    end
  end

  describe "the places of a store" do
    defp room(world),
      do: world |> as() |> MishkaCommerce.list_places!() |> Enum.find(&(not &1.main))

    test "are up to six, of names of their own, and an empty one can go and come back" do
      add = fn world, name ->
        act(world, "adds", &MishkaCommerce.add_place(%{name: name}, as(&1)))
      end

      world = shop() |> add.("Storeroom") |> assert_ok() |> add.("storeroom") |> assert_refused()
      world = thing(world, :room, room(world))

      remove = &MishkaCommerce.remove_place(&2 || thing(&1, :room), as(&1))

      world =
        world
        |> stocked(:mug, 2, at: :room)
        |> act("removes a full one", &remove.(&1, nil))
        |> assert_refused("units out of")
        |> act("removes the Shop", &remove.(&1, shop(&1)))
        |> assert_refused()
        |> changes(:mug, way: :take, units: 2)
        |> act("removes it", &remove.(&1, nil))
        |> assert_ok()

      world =
        Enum.reduce(~w(A B C D E), world, fn name, world -> world |> add.(name) |> assert_ok() end)

      world |> add.("F") |> assert_refused("6 places")
    end
  end

  describe "a visitor" do
    defp note(world, product) do
      [variant] =
        MishkaCommerce.Catalogue.Variant
        |> Ash.Query.for_read(:public_by_ids, %{ids: [variant(world, product).id]}, as(world))
        |> Ash.Query.load(:stock_note)
        |> Ash.read!()

      variant.stock_note
    end

    test "is told in stock, few left or sold out, and never a number" do
      world =
        shop()
        |> live(:pot, sold_out_way: :tell_me)
        |> live(:vase,
          sold_out_way: :pre_order,
          pre_order_ship_by: Date.add(Date.utc_today(), 9),
          pre_order_cap: 2
        )
        |> stocked(:mug, 50)
        |> stocked(:whisk, 2)
        |> person(:visitor)

      assert Enum.map([:mug, :whisk, :pot, :vase], &note(world, &1)) ==
               [:in_stock, :few_left, :tell_me, :pre_order]

      world = setting(world, "commerce.stock.say_few_left", false)
      assert note(world, :whisk) == :in_stock

      for query <- [[filter: %{stock_note: :few_left}], [filter: %{low_from: 5}]] do
        assert {:error, _refused} =
                 MishkaCommerce.Catalogue.Variant
                 |> Ash.Query.for_read(:public_read, %{}, as(world))
                 |> Ash.Query.filter_input(query[:filter])
                 |> Ash.read()
      end
    end

    test "does not meet a sold out product where the store hides it, but one sold ahead" do
      world =
        shop()
        |> live(:vase,
          sold_out_way: :pre_order,
          pre_order_ship_by: Date.add(Date.utc_today(), 9),
          pre_order_cap: 2
        )
        |> live(:lesson, count_stock: false)
        |> stocked(:mug, 1)
        |> person(:visitor)

      met = fn world ->
        ids =
          MishkaCommerce.Catalogue.Product
          |> Ash.Query.for_read(:public_read, %{}, as(world))
          |> Ash.read!()
          |> Enum.map(& &1.id)

        for name <- [:mug, :whisk, :vase, :lesson], thing(world, name).id in ids, do: name
      end

      assert met.(world) == [:mug, :whisk, :vase, :lesson]
      world = setting(world, "commerce.stock.hide_sold_out", true)
      assert met.(world) == [:mug, :vase, :lesson]
      world = stocked(world, :whisk, 1)
      assert met.(world) == [:mug, :whisk, :vase, :lesson]
    end
  end

  test "the list is one query for its rows, whatever their number" do
    world = Enum.reduce(1..6, shop(), &live(&2, :"p#{&1}"))

    load = [:on_shelf, :held, :to_sell, :state, :coming, :waiting, :lasts, :need]

    read = fn limit ->
      MishkaCommerce.list_stock!([load: load, page: [limit: limit]] ++ as(world))
    end

    {_two, two} = MishkaCommerce.Test.queries(fn -> read.(2) end)
    {%{results: rows}, all} = MishkaCommerce.Test.queries(fn -> read.(50) end)
    assert length(rows) == 8
    assert all == two
  end

  test "a product with units or a hold is kept from being deleted" do
    delete = &Ash.destroy(thing(&1, :mug), as(&1))

    shop()
    |> person(:owner)
    |> stocked(:mug, 1)
    |> act("deletes", delete)
    |> assert_refused("still has units on the shelf")
    |> tap(&hold(&1, :ana, mug: 1))
    |> act("deletes", delete)
    |> assert_refused("is held by a buyer")
  end
end
