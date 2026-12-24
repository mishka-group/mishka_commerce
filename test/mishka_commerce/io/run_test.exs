# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.RunTest do
  @moduledoc "What a run promises whatever its list is: a try writes nothing, no row goes in twice, and a file is for who asked."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Io

  require Ash.Query

  alias MishkaCmsCore.Accounts.UserPermission
  alias MishkaCommerce.{Events, Repo, Topics}
  alias MishkaCommerce.Io.{FilePart, Problem, Run, Running}

  @customer ["admin:dashboard:commerce:customer"]

  setup do
    %{world: world() |> store(:kiln) |> person(:owner)}
  end

  defp file(rows, heads \\ "name,price,sku"), do: Enum.join([heads | rows], "\r\n") <> "\r\n"
  defp mugs(numbers), do: file(for n <- numbers, do: "Mug #{n},#{n}.00,MUG-#{n}")

  defp names(world),
    do:
      MishkaCommerce.Catalogue.Product
      |> Ash.read!([load: :texts] ++ as(world))
      |> Enum.map(&hd(&1.texts).name)
      |> Enum.sort()

  defp now(run, world), do: MishkaCommerce.get_run!(run.id, as(world))

  describe "a try" do
    test "says what would happen, writes nothing and tells nobody", %{world: world} do
      Topics.subscribe("products", site_id(world))
      text = file(["Mug,28.00,MUG-1", "Vase,free,VASE-1"])
      run = imported(world, "products", text, try: true)

      assert %{state: :done, rows: 2, read: 2, added: 1, wrong: 1} = run
      assert [{3, "price", sentence}] = problems(run, world)
      assert sentence =~ "free"
      assert names(world) == []
      refute_received {:commerce, "products", _moment, _about}
    end

    test "is brought in for real with the same file", %{world: world} do
      run = imported(world, "products", mugs([1, 2]), try: true)
      assert names(world) == []

      run = run |> MishkaCommerce.run_for_real!(%{}, as(world)) |> work(world)
      assert %{state: :done, try: false, read: 2, added: 2, wrong: 0} = run
      assert names(world) == ["Mug 1", "Mug 2"]
      assert {:error, _done} = MishkaCommerce.run_for_real(run, %{}, as(world))
    end
  end

  describe "no row goes in twice" do
    test "when a person stops it and has it go on", %{world: world} do
      run = import_waiting(world, "products", mugs(1..4))
      stops_at(world, run, "MUG-3")

      assert %{state: :stopped, read: 2, added: 2} = work(run, world)
      assert names(world) == ["Mug 1", "Mug 2"]

      run = run |> now(world) |> MishkaCommerce.go_on_with_run!(%{}, as(world)) |> work(world)
      assert %{state: :done, read: 4, added: 4, wrong: 0} = run
      assert names(world) == ["Mug 1", "Mug 2", "Mug 3", "Mug 4"]
    end

    test "when its server is gone in the middle: another takes it up, and the first writes no more",
         %{world: world} do
      run = import_waiting(world, "products", mugs(1..4))
      stops_at(world, run, "MUG-3")
      run = work(run, world)

      died = died(run, DateTime.add(DateTime.utc_now(), -600))
      assert %{state: :done, read: 4, added: 4} = work(died, world)
      assert length(names(world)) == 4
      assert Running.through(died, fn _run -> flunk("the first job wrote") end) == :stopped
    end

    test "when a second job comes while the first still works", %{world: world} do
      run = world |> import_waiting("products", mugs([1])) |> died(DateTime.utc_now())
      assert %{state: :running, added: 0} = work(run, world)
      assert names(world) == []
    end

    test "when the same file is brought in again", %{world: world} do
      imported(world, "products", mugs(1..2), find_by: "sku")
      run = imported(world, "products", mugs(1..2), find_by: "sku")
      assert %{same: 2, added: 0, updated: 0, wrong: 0} = run
      assert length(names(world)) == 2
    end

    defp died(run, at) do
      run
      |> Ecto.Changeset.change(state: :running, claim: Ash.UUID.generate(), beat_at: at)
      |> Repo.update!()
    end

    defp stops_at(world, run, sku) do
      stopper = as(world)
      told = :counters.new(1, [])

      MishkaCommerce.Test.answer(store(world), Events.io_before_import(), fn %{rows: [row]} =
                                                                               asked ->
        if row["sku"] == sku and :counters.get(told, 1) == 0 do
          :counters.add(told, 1, 1)
          run.id |> MishkaCommerce.get_run!(stopper) |> MishkaCommerce.stop_run!(%{}, stopper)
        end

        {:ok, asked}
      end)
    end
  end

  describe "a file that cannot be brought in" do
    test "is refused whole, in words", %{world: world} do
      for {text, said} <- [
            {"name,price\r\n", "no rows"},
            {file(["1,2,3"], "one,two,three"), "none of the columns"},
            {~s(name,price\r\n"Mug,28.00\r\n), "quote"}
          ] do
        assert %{state: :failed, why: why, added: 0} = imported(world, "products", text)
        assert why =~ said, "#{inspect(why)} for #{inspect(text)}"
      end
    end

    test "or has too many rows", %{world: world} do
      world = setting(world, "commerce.io.most_rows", 100)
      assert %{state: :failed, why: why} = imported(world, "products", mugs(1..101))
      assert why =~ "100"
      assert names(world) == []
    end

    test "is named with its kind before a run is made", %{world: world} do
      assert {:error, error} = catch_asked(world, "rows.pdf")
      assert Exception.message(error) =~ "csv"
    end

    defp catch_asked(world, name) do
      asked = %{task: :import, list: "products", path: "/nowhere", file_name: name}
      MishkaCommerce.start_run(asked, as(world))
    end
  end

  describe "who may" do
    test "only the person who asked reads the run, its problems and its file", %{world: world} do
      run = imported(world, "products", file(["Vase,free,VASE-1"]))
      other = person(world, :another, :owner)

      assert {:error, _none} = MishkaCommerce.get_run(run.id, as(other))
      assert problems(run, other) == []
      assert [_problem] = problems(run, world)
      assert Ash.read!(FilePart, as(world)) == []
    end

    test "a list of another area is refused as it is asked for, and when the job starts", %{
      world: world
    } do
      clerk = person(world, :clerk, @customer)
      asked = %{task: :export, list: "products"}
      assert {:error, _refused} = MishkaCommerce.start_run(asked, as(clerk))

      run = MishkaCommerce.start_run!(%{asked | list: "customers"}, as(clerk))
      loses_all(person(clerk))
      assert :ok = Running.go(run)

      assert %{state: :failed, parts: 0} =
               Ash.get!(Run, run.id, tenant: site_id(world), authorize?: false)
    end

    defp loses_all(%{id: id}) do
      UserPermission
      |> Ash.Query.filter(user_id == ^id)
      |> Ash.bulk_destroy!(:destroy, %{}, authorize?: false)
    end

    test "another store has none of it", %{world: world} do
      run = imported(world, "products", file(["Vase,free,VASE-1"]))
      other = world |> store(:mill) |> person(:owner)
      assert {:error, _none} = MishkaCommerce.get_run(run.id, as(other))
      assert problems(run, other) == []
      assert {:error, _refused} = MishkaCommerce.run_for_real(run, %{}, as(other))
    end

    test "nobody reads or asks in another store by naming it", %{world: world} do
      other = world |> store(:mill) |> person(:owner)
      imported(other, "products", file(["Vase,free,VASE-1"]))
      elsewhere = [actor: person(world), tenant: site_id(other)]

      for resource <- [Run, Problem, FilePart] do
        assert Ash.read!(resource, elsewhere) == []
        assert {:error, _no_store} = Ash.read(resource, actor: person(world))

        assert {:error, _not_a_master} =
                 Ash.read(resource, actor: person(world), action: :master_read)
      end

      assert {:error, _refused} =
               MishkaCommerce.start_run(%{task: :export, list: "products"}, elsewhere)
    end
  end

  test "a plugin changes the rows of a file, and refuses one with its own sentence", %{
    world: world
  } do
    MishkaCommerce.Test.answer(store(world), Events.io_before_import(), fn
      %{rows: [%{"sku" => "MUG-2"}]} -> {:refuse, "We do not sell this."}
      %{rows: rows} = asked -> {:ok, %{asked | rows: Enum.map(rows, &%{&1 | "name" => "Cup"})}}
    end)

    run = imported(world, "products", mugs([1, 2]))
    assert %{added: 1, wrong: 1} = run
    assert names(world) == ["Cup"]
    assert [{3, nil, "We do not sell this."}] = problems(run, world)
  end

  test "it is deleted with its file and its problems once its days are over", %{world: world} do
    run = imported(world, "products", file(["Vase,free,VASE-1"]))
    system = [tenant: site_id(world), authorize?: false]
    assert [_part] = Ash.read!(FilePart, system)

    run
    |> Ecto.Changeset.change(keep_until: DateTime.add(DateTime.utc_now(), -60))
    |> Repo.update!()

    AshOban.Test.schedule_and_run_triggers({Run, :prune})
    assert {:error, _gone} = MishkaCommerce.get_run(run.id, as(world))
    assert Ash.read!(FilePart, system) == []
  end

  test "its job does it, and the person is told when it is through", %{world: world} do
    event = [:mishka_cms, :commerce_io, :ended]
    MishkaCommerce.Test.watch_telemetry([event], site_id(world))
    run = MishkaCommerce.start_run!(%{task: :export, list: "products"}, as(world))
    assert %{failure: 0} = Oban.drain_queue(queue: :commerce_io)
    assert %{state: :done, file_name: "products-" <> _day} = now(run, world)

    assert_received {:telemetry, ^event, _counts,
                     %{list: "products", task: :export, state: :done}}
  end
end
