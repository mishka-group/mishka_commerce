# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.DiscountTest do
  @moduledoc "A discount of a store: making one, its state, its days and its codes."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers
  import MishkaCommerce.Test.Offers

  require Ash.Query

  alias MishkaCmsCore.Notify.Notification
  alias MishkaCommerce.Amount
  alias MishkaCommerce.EventLog
  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerce.Offers.{CodeFile, Codes, Discount, DiscountCode, MoreCodes}
  alias MishkaCommerce.Repo
  alias MishkaCommerce.Test

  @base %{name: "Spring", kind: "percent", percent: 10}

  defp makes(world, facts),
    do:
      act(
        world,
        "makes a discount",
        &MishkaCommerce.create_discount(Map.merge(@base, Map.new(facts)), as(&1)),
        keep: :made
      )

  defp does(world, what, fun, name \\ :spring),
    do: act(world, what, &fun.(thing(&1, name), as(&1)), keep: name)

  defp state(world, name \\ :spring), do: thing(again(world, name), name).state

  setup do
    %{world: world() |> store(:kiln) |> person(:owner)}
  end

  describe "making one" do
    test "a code is kept in capitals and is one in its store", %{world: world} do
      world
      |> makes(code: " spring10 ")
      |> assert_ok()
      |> again(:made)
      |> tap(&assert(thing(&1, :made).code == "SPRING10"))
      |> makes(code: "Spring10")
      |> assert_refused("exists already")
      |> store(:matcha)
      |> person(:owner)
      |> makes(code: "SPRING10")
      |> assert_ok()
    end

    test "a code that was left empty is made, and nobody guesses it", %{world: world} do
      codes =
        for _twice <- 1..2 do
          world
          |> makes(code: nil)
          |> assert_ok()
          |> again(:made)
          |> thing(:made)
          |> Map.get(:code)
        end

      assert Enum.all?(codes, &(&1 =~ ~r/\A[A-HJKMNP-Z2-9]{10}\z/))
      assert Enum.uniq(codes) == codes
    end

    test "each field has its own limit, in words", %{world: world} do
      for {facts, words} <- [
            {[code: "AB"], "3 to 20"},
            {[code: "WITH SPACE"], "3 to 20"},
            {[code: "OK10", percent: nil], "required"},
            {[code: "OK10", percent: 101], "less than or equal to"},
            {[code: "OK10", percent: 0], "greater than or equal to"},
            {[code: "OK10", kind: "amount"], "required"},
            {[code: "OK10", kind: "amount", amount: Amount.of("USD", "1000.01")], "at most"},
            {[code: "OK10", kind: "amount", amount: Amount.of("USD", 0)], "must be more than 0"},
            {[code: "OK10", kind: "amount", amount: Amount.of("EUR", 5)],
             "in another currency than the store charges in"},
            {[code: "OK10", cart_from: Amount.of("EUR", 5)],
             "in another currency than the store charges in"},
            {[code: "OK10", kind: "nothing_known"], "kind"},
            {[code: "OK10", name: nil], "required"},
            {[code: "OK10", limit_total: 100_001], "less than or equal to"},
            {[code: "OK10", segment_id: Ash.UUID.generate()], "segment"},
            {[code: "OK10", start: :later], "required"},
            {[code: "OK10", start: :later, starts_on: ~D[2020-01-01]], "after today"},
            {[code: "OK10", ends_on: ~D[2020-01-01]], "The end cannot be before the start ("}
          ],
          do: world |> makes(facts) |> assert_refused(words)
    end

    test "an automatic one has no code, and a kind keeps only its own numbers", %{world: world} do
      world =
        world
        |> makes(automatic: true, kind: "amount", amount: Amount.of("USD", 5))
        |> assert_ok()

      made = thing(again(world, :made), :made)
      assert {made.code, made.percent, Amount.plain(made.amount)} == {nil, nil, "5.00"}
      assert Amount.plain(made.cart_from) == "0.00"
      assert {made.state, made.currency} == {:on, "USD"}
    end

    test "an amount is held to the store's currency" do
      world()
      |> store(:matcha)
      |> person(:owner)
      |> makes(code: "YEN", kind: "amount", amount: Amount.of("JPY", 100_000))
      |> assert_ok()
    end

    test "the table holds its amounts to one currency too", %{world: world} do
      world = discount(world, :five, kind: "amount", amount: "5.00")

      for name <- ~w(amount cart_from) do
        assert {:error, %{postgres: %{constraint: "discount_one_currency"}}} =
                 Repo.query(
                   "UPDATE mishka_commerce_discounts SET #{name} = '(EUR,9)' WHERE id = $1",
                   [Ecto.UUID.dump!(thing(world, :five).id)],
                   mode: :savepoint
                 )
      end
    end

    test "only who holds the discount permission makes, reads or changes one", %{world: world} do
      world
      |> discount(:spring)
      |> person(:packer)
      |> makes(code: "OK10")
      |> assert_forbidden()
      |> does("pauses", &MishkaCommerce.pause_discount/2)
      |> assert_forbidden()
      |> reads_nothing()
      |> person(:visitor)
      |> reads_nothing()
    end
  end

  defp reads_nothing(world) do
    assert {:ok, []} = MishkaCommerce.list_discounts(as(world))
    assert {:ok, []} = MishkaCommerce.discount_codes(thing(world, :spring).id, as(world))
    world
  end

  describe "one state" do
    test "follows from what a person decided, the days and the uses", %{world: world} do
      today = TimeZones.today(site_id(world))
      later = Date.add(today, 3)

      world =
        world
        |> discount(:now)
        |> discount(:draft, start: :draft)
        |> discount(:later, start: :later, starts_on: later, ends_on: Date.add(later, 1))
        |> discount(:today_only, ends_on: today)

      assert state(world, :now) == :on
      assert state(world, :draft) == :draft
      assert state(world, :later) == :scheduled
      assert state(world, :today_only) == :on
    end

    test "a day begins at midnight in the time zone of the store" do
      for {store, zone} <- [kiln: "America/Los_Angeles", matcha: "Asia/Tokyo"] do
        world = world() |> store(store, time_zone: zone)
        later = Date.add(TimeZones.today(site_id(world)), 5)

        spring =
          world
          |> discount(:spring, start: :later, starts_on: later, ends_on: later)
          |> thing(:spring)

        assert spring.starts_at |> DateTime.shift_zone!(zone) |> DateTime.to_naive() ==
                 NaiveDateTime.new!(later, ~T[00:00:00.000000])

        assert spring.ends_at |> DateTime.shift_zone!(zone) |> DateTime.to_date() ==
                 Date.add(later, 1)
      end
    end

    test "pause, resume, start now and its undo", %{world: world} do
      later = Date.add(TimeZones.today(site_id(world)), 3)

      world =
        world
        |> discount(:spring)
        |> does("pauses", &MishkaCommerce.pause_discount/2)
        |> tap(&assert(state(&1) == :off))
        |> does("pauses twice", &MishkaCommerce.pause_discount/2)
        |> assert_refused()
        |> does("resumes", &MishkaCommerce.resume_discount/2)
        |> tap(&assert(state(&1) == :on))
        |> discount(:later, start: :later, starts_on: later, ends_on: Date.add(later, 9))
        |> does("starts now", &MishkaCommerce.start_discount/2, :later)
        |> again(:later)

      started = thing(world, :later)
      assert {started.state, started.ends_on} == {:on, Date.add(later, 9)}

      world
      |> does(
        "undoes",
        &MishkaCommerce.put_discount_back(&1, %{status: :on, starts_on: later}, &2),
        :later
      )
      |> assert_ok()
      |> tap(&assert(state(&1, :later) == :scheduled))
    end

    test "a changed day moves the state, and one that passed ends it", %{world: world} do
      today = TimeZones.today(site_id(world))
      changes = fn facts -> &MishkaCommerce.update_discount(&1, facts, &2) end

      world
      |> discount(:spring)
      |> does("waits", changes.(%{starts_on: Date.add(today, 2)}))
      |> tap(&assert(state(&1) == :scheduled))
      |> does("ended", changes.(%{starts_on: Date.add(today, -5), ends_on: Date.add(today, -1)}))
      |> tap(&assert(state(&1) == :ended))
      |> does("starts now", &MishkaCommerce.start_discount/2)
      |> assert_refused("last day has passed")
    end
  end

  describe "deleting" do
    test "asks for a pause first, frees the code, and comes back with it", %{world: world} do
      world =
        world
        |> discount(:spring, code: "SPRING10")
        |> does("deletes", &MishkaCommerce.remove_discount/2)
        |> assert_refused("Pause it first")
        |> does("pauses", &MishkaCommerce.pause_discount/2)
        |> does("deletes", &MishkaCommerce.remove_discount/2)
        |> assert_ok()

      assert MishkaCommerce.list_discounts!(as(world)) == []
      assert price(world, "SPRING10").why_not.reason == :unknown

      world
      |> does("undoes", &MishkaCommerce.restore_discount/2)
      |> assert_ok()
      |> again(:spring)
      |> tap(&assert(thing(&1, :spring).code == "SPRING10"))
      |> does("deletes", &MishkaCommerce.remove_discount/2)
      |> discount(:other, code: "SPRING10")
      |> does("undoes too late", &MishkaCommerce.restore_discount/2)
      |> assert_refused("exists already")
    end
  end

  describe "a copy" do
    defp copied(world, of) do
      world
      |> act("duplicates", &MishkaCommerce.duplicate_discount(thing(&1, of).id, as(&1)),
        keep: :copy
      )
      |> assert_ok()
      |> again(:copy)
    end

    test "is a draft with the same rules, no uses, and none of the single codes", %{world: world} do
      world =
        world
        |> customer(:mara)
        |> discount(:spring, code: "SPRING10", limit_total: 5)
        |> buys(:first, "SPRING10", by: :mara)
        |> assert_ok()

      %{id: id} = thing(world, :spring)

      MishkaCommerce.make_discount_codes!(id, 20, %{prefix: "MAKERS"}, as(world))
      copy = world |> copied(:spring) |> thing(:copy)

      assert {copy.name, copy.state, copy.uses_count} == {"Spring, copy", :draft, 0}
      assert {copy.percent, copy.limit_total} == {10, 5}
      assert MishkaCommerce.discount_codes!(copy.id, as(world)) == []

      assert [%{batch: nil, uses_count: 0}] =
               MishkaCommerce.Offers.DiscountCode
               |> Ash.Query.filter_input(%{discount_id: copy.id})
               |> Ash.read!(tenant: copy.site_id, authorize?: false)
    end

    test "has a code of its own that nobody works out from the first", %{world: world} do
      world = discount(world, :spring, code: nil)
      codes = for _ <- 1..20, do: world |> copied(:spring) |> thing(:copy) |> Map.get(:code)

      assert length(Enum.uniq([thing(world, :spring).code | codes])) == 21
      assert Enum.all?(codes, &(&1 =~ ~r/\A[A-HJKMNP-Z2-9]{10}\z/))

      shared =
        for a <- codes, b <- codes, a < b, do: String.slice(a, 0, 5) == String.slice(b, 0, 5)

      refute Enum.any?(shared)
    end

    test "gets the code its seller types, until it starts", %{world: world} do
      typed = fn world, code ->
        does(world, "types #{code}", &MishkaCommerce.update_discount(&1, %{new_code: code}, &2))
      end

      world
      |> discount(:other, code: "TAKEN")
      |> discount(:spring, code: "SPRING10", start: :draft)
      |> typed.("no good")
      |> assert_refused("letters and digits")
      |> typed.("taken")
      |> assert_refused("exists already")
      |> typed.("summer")
      |> assert_ok()
      |> again(:spring)
      |> tap(&assert(thing(&1, :spring).code == "SUMMER"))
      |> discount(:next, code: "SPRING10", start: :draft)
      |> does("starts", &MishkaCommerce.start_discount/2, :next)
      |> assert_ok()
      |> again(:next)
      |> does("types", &MishkaCommerce.update_discount(&1, %{new_code: "LATER"}, &2), :next)
      |> assert_refused("while the discount is a draft")
    end
  end

  describe "many codes at once" do
    defp many(world, count, prefix \\ nil),
      do:
        does(
          world,
          "makes #{count} codes",
          &MishkaCommerce.make_discount_codes(&1, count, %{prefix: prefix}, &2)
        )

    test "500 are made, exported, and none is like another", %{world: world} do
      world = world |> discount(:spring) |> many(500, "makers") |> assert_ok()
      %{id: id} = thing(world, :spring)
      codes = MishkaCommerce.discount_codes!(id, as(world))

      assert codes |> MapSet.new(& &1.code) |> MapSet.size() == 500
      assert Enum.all?(codes, &(&1.code =~ ~r/\AMAKERS-[A-HJKMNP-Z2-9]{10}\z/ and &1.limit == 1))

      {:ok, file} =
        CodeFile
        |> Ash.get!(id, tenant: site_id(world), actor: person(world))
        |> CodeFile.file()

      assert length(String.split(file.body, "\r\n", trim: true)) == 501
      assert file.filename =~ ~r/\Amakers-codes-.*\.csv\z/
      assert file.body =~ hd(codes).code
    end

    test "more start the same way, at most 5,000 in all, and a prefix is of one discount", %{
      world: world
    } do
      world =
        world
        |> discount(:spring)
        |> many(2, "a")
        |> assert_refused("2 to 10")
        |> many(2, "MAKERS")
        |> many(3, "OTHER")
        |> assert_ok()
        |> again(:spring)

      assert {thing(world, :spring).batch, thing(world, :spring).batch_count} == {"MAKERS", 5}

      world
      |> many(4_996)
      |> assert_refused("5,000")
      |> discount(:autumn)
      |> does(
        "takes the prefix",
        &MishkaCommerce.make_discount_codes(&1, 1, %{prefix: "MAKERS"}, &2),
        :autumn
      )
      |> assert_refused("another discount")
    end

    defp made_by_the_job(world) do
      AshOban.Test.schedule_and_run_triggers({Discount, :make_rest}, actor: nil)
      again(world, :spring)
    end

    defp codes_of(world) do
      %{codes_waiting: waiting, batch_count: made} = thing(again(world, :spring), :spring)
      {made, waiting}
    end

    defp file(world) do
      CodeFile
      |> Ash.get!(thing(world, :spring).id, tenant: site_id(world), actor: person(world))
      |> CodeFile.file()
    end

    test "above 500, a job makes the others and tells who asked", %{world: world} do
      Test.watch_telemetry([[:mishka_cms, :commerce_offers, :codes]], site_id(world))
      world = world |> discount(:spring) |> many(1_200, "MAKERS") |> assert_ok()

      assert codes_of(world) == {500, 700}
      assert file(world) == :none
      world |> many(3_801) |> assert_refused("5,000")

      world = made_by_the_job(world)
      assert codes_of(world) == {1_200, 0}
      assert {:ok, %{body: body}} = file(world)
      assert length(String.split(body, "\r\n", trim: true)) == 1_201

      for count <- [500, 500, 200],
          do: assert_received({:telemetry, _codes, %{count: ^count}, _store})

      me = person(world).id
      told = Ash.Query.filter(Notification, type == "commerce:discount:codes_ready")
      assert [%{user_id: ^me}] = Ash.read!(told, authorize?: false)
    end

    test "the job stops when the codes are deleted, or the discount is", %{world: world} do
      dropped =
        world
        |> discount(:spring)
        |> many(600, "MAKERS")
        |> does("drops them", &MishkaCommerce.drop_discount_codes/2)
        |> assert_ok()
        |> made_by_the_job()

      assert codes_of(dropped) == {0, 0}

      world
      |> discount(:spring)
      |> many(600, "OTHERS")
      |> does("pauses", &MishkaCommerce.pause_discount/2)
      |> does("deletes", &MishkaCommerce.remove_discount/2)
      |> assert_ok()
      |> made_by_the_job()
      |> tap(&assert(codes_of(&1) == {0, 100}))
      |> does("undoes", &MishkaCommerce.restore_discount/2)
      |> made_by_the_job()
      |> tap(&assert(codes_of(&1) == {600, 0}))
    end

    test "deleted between two batches, the discount gets no more of them", %{world: world} do
      world =
        world
        |> discount(:spring)
        |> many(1_600, "MAKERS")
        |> does("pauses", &MishkaCommerce.pause_discount/2)

      own = site_id(world)

      deletes = fn
        _event, _count, %{site_id: ^own}, _none ->
          world |> does("deletes", &MishkaCommerce.remove_discount/2) |> assert_ok()

        _event, _count, _other_store, _none ->
          :ok
      end

      handler = make_ref()
      :telemetry.attach(handler, [:mishka_cms, :commerce_offers, :codes], deletes, nil)
      on_exit(fn -> :telemetry.detach(handler) end)

      assert MoreCodes.make(thing(world, :spring), person(world).id) == :ok
      assert codes_of(world) == {0, 600}
    end

    test "deleted, they stop working, and the main code stays", %{world: world} do
      world = world |> discount(:spring, code: "MAIN") |> many(3, "MAKERS")
      [one | _] = MishkaCommerce.discount_codes!(thing(world, :spring).id, as(world))
      assert Amount.plain(price(world, one.code).off) == "4.80"

      world = world |> does("drops them", &MishkaCommerce.drop_discount_codes/2) |> assert_ok()
      assert price(world, one.code).why_not.reason == :unknown
      assert Amount.plain(price(world, "MAIN").off) == "4.80"
    end

    test "the file is of who may read the discount", %{world: world} do
      world = world |> discount(:spring) |> many(1, "MAKERS")
      id = thing(world, :spring).id
      stranger = world |> store(:matcha) |> person(:owner)

      assert {:error, _} =
               Ash.get(CodeFile, id, tenant: site_id(stranger), actor: person(stranger))

      packer = person(world, :packer)
      assert {:error, _} = Ash.get(CodeFile, id, tenant: site_id(world), actor: person(packer))
    end

    # 30,000 letters over 31 are 968 each, and five deviations of a fair draw are 153.
    test "a drawn code is even over its letters" do
      drawn = "AB" |> Codes.made(3_000) |> Enum.map_join(&String.slice(&1, 3..-1//1))
      counts = drawn |> String.graphemes() |> Enum.frequencies()
      assert map_size(counts) == 31
      assert Enum.all?(counts, fn {_letter, count} -> count in 815..1_121 end)
    end
  end

  test "a limit is never set below the uses there are", %{world: world} do
    world
    |> discount(:spring, code: "SPRING10")
    |> customer(:mara)
    |> buys(:one, "SPRING10", by: :mara)
    |> buys(:two, "SPRING10", by: :mara)
    |> assert_ok()
    |> again(:spring)
    |> does("limits it", &MishkaCommerce.update_discount(&1, %{limit_total: 1}, &2))
    |> assert_refused("already")
    |> does("limits it", &MishkaCommerce.update_discount(&1, %{limit_total: 2}, &2))
    |> assert_ok()
    |> tap(&assert(state(&1) == :used_up))
  end

  test "what staff do is in the event log, and a code is not", %{world: world} do
    world =
      world
      |> makes(code: "HUSHHUSH")
      |> assert_ok()
      |> does("pauses", &MishkaCommerce.pause_discount/2, :made)

    events =
      EventLog
      |> Ash.read!(authorize?: false)
      |> Enum.filter(&(&1.record_id == thing(world, :made).id))

    assert events |> Enum.map(& &1.action) |> Enum.sort() == [:create, :pause]
    refute inspect(events, limit: :infinity) =~ "HUSHHUSH"

    codes = Ash.read!(DiscountCode, tenant: site_id(world), authorize?: false)
    refute inspect(codes) =~ "HUSHHUSH"
  end
end
