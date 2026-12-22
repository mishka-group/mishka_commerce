# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.RaceTest do
  @moduledoc """
  Many buyers at the same instant, each in a transaction on a connection of its own: the sandbox is off for this
  module and the buyers share a plain pool as in production, so the locks and the checks are the database's
  real ones. Run with `--repeat-until-failure 300`.

  `MishkaCommerce.Test.AtOnce` gives each person a connection of the tests' pool, which has too few for fifty buyers;
  here they queue for a pool of their own, as in production. It is never async, as that one: what is committed is
  swept, whoever made it.

  `mix test --only measure` prints how long fifty checkouts of one product take.
  """

  use ExUnit.Case, async: false

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Stock
  import MishkaCommerce.Test.World

  alias Ecto.Adapters.SQL.Sandbox
  alias MishkaCommerce.{Repo, Stock}
  alias MishkaCommerce.Stock.{BackInStockRequest, Hold, Short}
  alias MishkaCommerce.Store.{Mailbox, Mailboxes}

  @pool 20

  setup_all do
    Sandbox.mode(Repo, :auto)

    start_supervised!(
      {Repo, name: :race_pool, pool: DBConnection.ConnectionPool, pool_size: @pool, log: false}
    )

    sweep()

    on_exit(fn ->
      sweep()
      Sandbox.mode(Repo, :manual)
    end)
  end

  # What is committed outlives the run. Before too, for a run that was killed.
  defp sweep do
    for table <- ~w(oban_jobs user_permissions users sites),
        do: Repo.query!("DELETE FROM #{table}")
  end

  setup do
    %{world: world() |> store(:race) |> live(:mug) |> live(:whisk) |> live(:bowl)}
  end

  # Every one waits for the word, so they all start together.
  defp at_once(many, fun) do
    test = self()

    tasks = Enum.map(many, &Task.async(fn -> waits(&1, fun, test) end))

    for %{pid: pid} <- tasks, do: assert_receive({:ready, ^pid})
    for %{pid: pid} <- tasks, do: send(pid, :go)
    Task.await_many(tasks, 60_000)
  end

  defp waits(one, fun, test) do
    Repo.put_dynamic_repo(:race_pool)
    send(test, {:ready, self()})

    receive do
      :go -> :timer.tc(fn -> fun.(one) end)
    end
  end

  defp answers(timed), do: Enum.map(timed, &elem(&1, 1))
  defp won(answers), do: Enum.count(answers, &match?({:ok, _done}, &1))

  # Anything else that is no answer of the stock, such as a deadlock, is a failure of its own.
  defp refused?({:error, %Short{}}), do: true
  defp refused?({:error, error}), do: flunk(inspect(error))
  defp refused?({:ok, _done}), do: false

  test "one of two gets the last unit", %{world: world} do
    world = stocked(world, :mug, 1)
    answers = [:ana, :ben] |> at_once(&hold(world, &1, mug: 1)) |> answers()

    assert won(answers) == 1
    assert Enum.count(answers, &refused?/1) == 1
    world |> assert_stock(:mug, on_shelf: 1, held: 1) |> assert_adds_up()
  end

  test "eight at the last three units over two places get three", %{world: world} do
    world = world |> stocked(:mug, 2) |> place(:back) |> stocked(:mug, 1, at: :back)
    answers = 1..8 |> at_once(&hold(world, {:cart, &1}, mug: 1)) |> answers()

    assert won(answers) == 3
    assert Enum.count(answers, &refused?/1) == 5
    world |> assert_stock(:mug, held: 3, to_sell: 0) |> assert_adds_up()
  end

  test "sets that share parts, in any order, never wait for each other for good", %{world: world} do
    world =
      world
      |> live(:one, parts: [mug: 1, whisk: 1, bowl: 1])
      |> live(:two, parts: [bowl: 1, mug: 2])
      |> live(:three, parts: [whisk: 2, bowl: 1])

    world = Enum.reduce([:mug, :whisk, :bowl], world, &stocked(&2, &1, 9))

    answers =
      1..12
      |> at_once(fn number ->
        hold(world, {:cart, number}, [{Enum.at([:one, :two, :three], rem(number, 3)), 1}, mug: 1])
      end)
      |> answers()

    assert Enum.all?(answers, &(match?({:ok, _hold}, &1) or refused?(&1)))
    assert won(answers) > 0
    assert_adds_up(world)
  end

  test "a payment and the clock at the same moment: the buyer has the units, once", %{
    world: world
  } do
    world = stocked(world, :mug, 1)
    {:ok, _hold} = hold(world, :ana, mug: 1)
    soon = DateTime.add(DateTime.utc_now(), -1)
    :ok = Stock.extend(id(world, :ana), site_id(world), soon)
    %{id: hold_id} = Ash.get!(Hold, %{cart_id: id(world, :ana)}, system(world))

    answers =
      [:pay, :clock, :pay, :clock]
      |> at_once(fn
        :pay -> take(world, :ana, mug: 1)
        :clock -> expire(world, hold_id)
      end)
      |> answers()

    assert Enum.all?([Enum.at(answers, 0), Enum.at(answers, 2)], &match?({:ok, _hold}, &1))
    world |> assert_stock(:mug, on_shelf: 1, held: 1, to_sell: 0) |> assert_adds_up()
  end

  defp expire(world, hold_id) do
    Hold
    |> Ash.get!(hold_id, system(world))
    |> Ash.Changeset.for_update(:system_expire, %{}, system(world))
    |> Ash.update()
  end

  defp system(world), do: [tenant: site_id(world), authorize?: false]

  test "the clock and the buyer who leaves give the units back once", %{world: world} do
    world = stocked(world, :mug, 5)
    {:ok, %{id: hold_id}} = hold(world, :ana, mug: 2)
    :ok = Stock.extend(id(world, :ana), site_id(world), DateTime.add(DateTime.utc_now(), -1))

    at_once([:clock, :leave, :clock, :leave], fn
      :clock -> expire(world, hold_id)
      :leave -> Stock.release(site_id(world), cart: id(world, :ana))
    end)

    world |> assert_stock(:mug, held: 0, to_sell: 5) |> assert_adds_up()
  end

  test "one cart asked twice at once holds its units once", %{world: world} do
    world = stocked(world, :mug, 5)
    answers = 1..4 |> at_once(fn _again -> hold(world, :ana, mug: 2) end) |> answers()

    assert won(answers) == 4
    world |> assert_stock(:mug, held: 2) |> assert_adds_up()
  end

  test "people who change, move and count while buyers buy leave numbers that add up", %{
    world: world
  } do
    world = world |> stocked(:mug, 20) |> place(:back)
    %{id: shop} = shop(world)
    %{id: back} = thing(world, :back)

    1..12
    |> at_once(fn
      number when rem(number, 3) == 0 ->
        hold(world, {:cart, number}, mug: 2)

      number when rem(number, 3) == 1 ->
        move(world, shop, back)

      _number ->
        MishkaCommerce.change_stock(shelf(world, :mug), %{way: :take, units: 1}, system(world))
    end)
    |> answers()
    |> Enum.each(&assert({:ok, _done} = &1))

    world |> assert_stock(:mug, on_shelf: 16, held: 8) |> assert_adds_up()
  end

  test "of two who count the same shelf at once one is saved, and the other counts again", %{
    world: world
  } do
    world = stocked(world, :mug, 20)
    %{id: id} = shelf(world, :mug)

    answers =
      [18, 17]
      |> at_once(&Stock.count([%{id: id, units: &1, seen: 20}], system(world)))
      |> answers()

    assert won(answers) == 1
    assert [error] = for({:error, error} <- answers, do: Exception.message(error))
    assert error =~ "Count it again"
    assert %{to_sell: left} = shelf(world, :mug)
    assert left in [17, 18]
    assert_adds_up(world)
  end

  test "of two who receive one batch at once its units come in once", %{world: world} do
    lines = [%{variant_id: shelf(world, :mug).id, quantity: 8}]
    facts = %{name: "Firing", arrives_in: 0, lines: lines}
    {:ok, batch} = MishkaCommerce.expect_batch(facts, system(world))

    answers =
      1..2
      |> at_once(fn _one -> MishkaCommerce.receive_batch(batch, system(world)) end)
      |> answers()

    assert won(answers) == 1
    world |> assert_stock(:mug, on_shelf: 8, coming: 0) |> assert_adds_up()
  end

  defp move(world, from, to),
    do: MishkaCommerce.move_stock(shelf(world, :mug), from, to, 1, system(world))

  @tag :measure
  test "fifty buyers of one product", %{world: world} do
    world = stocked(world, :mug, 40)
    {:ok, _warm} = hold(world, :warm, whisk: 1) |> then(fn _ -> hold(world, :warm, []) end)
    {alone, {:ok, _hold}} = :timer.tc(fn -> hold(world, :alone, mug: 1) end)
    Stock.release(site_id(world), cart: id(world, :alone))

    {all, timed} = :timer.tc(fn -> at_once(1..50, &hold(world, {:cart, &1}, mug: 1)) end)
    waits = timed |> Enum.map(&elem(&1, 0)) |> Enum.sort()

    assert timed |> answers() |> won() == 40
    world |> assert_stock(:mug, held: 40, to_sell: 0) |> assert_adds_up()

    IO.puts(
      "\none alone #{div(alone, 1000)} ms; fifty at once: all in #{div(all, 1000)} ms, " <>
        "half within #{waits |> Enum.at(24) |> div(1000)} ms, the last #{waits |> List.last() |> div(1000)} ms"
    )
  end

  describe "back in stock requests for one address" do
    setup %{world: world} do
      names = [:pot, :jug, :cup, :lid, :dish]
      world = Enum.reduce(names, world, &live(&2, &1, sold_out_way: :tell_me))
      %{world: world, wanted: Enum.map(names, &variant(world, &1).id)}
    end

    defp asks(id, visitor, site_id) do
      MishkaCommerce.tell_me_when_back(id, "ana@example.com", %{consent: true},
        tenant: site_id,
        context: %{commerce_visitor: visitor}
      )
    end

    defp of_ana(site_id), do: Ash.read!(BackInStockRequest, tenant: site_id, authorize?: false)

    test "asked at once by forty visitors make three emails and no more", ctx do
      site_id = site_id(ctx.world)
      asked = for visitor <- 1..8, id <- ctx.wanted, do: {id, visitor}

      answers = asked |> at_once(fn {id, visitor} -> asks(id, visitor, site_id) end) |> answers()

      assert Enum.uniq(answers) == [:ok]
      assert length(of_ana(site_id)) == 3
      assert [%{asks: 3}] = Ash.read!(Mailbox, tenant: site_id, authorize?: false)
    end

    test "never pass a stop that arrives between them", ctx do
      site_id = site_id(ctx.world)
      key = Mailboxes.key("ana@example.com", site_id)
      jobs = [:stop | Enum.with_index(ctx.wanted)]

      run = fn
        :stop -> MishkaCommerce.stop_emails(key, tenant: site_id)
        {id, visitor} -> asks(id, visitor, site_id)
      end

      jobs |> at_once(run) |> answers()

      assert Mailboxes.quiet?("ana@example.com", site_id)
      for %{id: id} <- of_ana(site_id), do: assert(Stock.letter(id, site_id) == :silent)

      count = length(of_ana(site_id))
      ctx.wanted |> Enum.with_index() |> at_once(run) |> answers()
      assert length(of_ana(site_id)) == count
    end
  end
end
