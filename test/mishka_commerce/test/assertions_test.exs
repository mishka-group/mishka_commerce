# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.AssertionsTest do
  use MishkaCommerce.Test.Case, async: true

  import Ecto.Query, only: [from: 2]

  alias MishkaCommerce.{Events, PluginRun}
  alias MishkaCommerce.Store.StoreProfile

  @notice Events.order_paid()

  defmodule Parcel do
    @moduledoc "A job nobody runs."
    use Oban.Worker, queue: :default

    @impl true
    def perform(_job), do: :ok
  end

  setup do
    %{world: world() |> store(:kiln) |> store(:shop) |> person(:owner)}
  end

  defp failed(fun), do: assert_raise(ExUnit.AssertionError, fun).message

  defp say(world, answer), do: act(world, "tries", fn _world -> answer end)

  defp rename(world, name) do
    details = %{legal_name: name, address: "14 Clay Street"}

    act(
      world,
      "renames the store",
      &MishkaCommerce.update_store_profile(profile(&1), details, as(&1))
    )
  end

  test "a refusal is told from an answer, whatever its form", %{world: world} do
    for done <- [:ok, {:ok, 1}, nil, 7], do: world |> say(done) |> assert_ok()

    for {refused, why} <- [
          {{:refuse, "Sold out."}, "Sold out"},
          {{:error, "No."}, ~r/^No/},
          {{:error, :closed}, "closed"}
        ],
        do: world |> say(refused) |> assert_refused() |> assert_refused(why)

    world |> rename("") |> assert_refused("legal_name")
  end

  test "a wrong word about the answer fails with the story", %{world: world} do
    assert failed(fn -> world |> say(:ok) |> assert_refused() end) =~ "shop: owner tries -> done"
    assert failed(fn -> world |> say(:ok) |> assert_forbidden() end) =~ "not forbidden"

    no = say(world, {:refuse, "Sold out."})
    assert failed(fn -> assert_ok(no) end) =~ "refused: Sold out."
    assert failed(fn -> assert_refused(no, "Closed") end) =~ "not with \"Closed\""
    assert failed(fn -> assert_forbidden(no) end) =~ "not forbidden"
  end

  test "a notice is told once, and a second time or none fails", %{world: world} do
    tell = fn world -> PluginRun.tell(@notice, %{order: 1}, site_id(world)) end

    twice = fn world ->
      tell.(world)
      tell.(world)
    end

    once = act(world, "pays", tell)
    assert_told(once, @notice)
    assert failed(fn -> refute_told(once, @notice) end) =~ "was told"
    assert failed(fn -> assert_told(once, @notice, & &1) end) =~ "hear/2"
    assert failed(fn -> world |> act("pays", twice) |> assert_told(@notice) end) =~ "2 times"
    assert failed(fn -> world |> say(:ok) |> assert_told(@notice) end) =~ "0 times"
  end

  test "what the pages were told is of the current store", %{world: world} do
    renamed = world |> rename("Clay Ltd") |> assert_announced("store", :changed)

    assert failed(fn -> renamed |> store(:kiln) |> assert_announced("store", :changed) end) =~
             "not told store changed"
  end

  test "a step changes the rows it says, in every store, and no other", %{world: world} do
    world
    |> assert_unchanged(&say(&1, :ok))
    |> assert_changes(%{StoreProfile => %{changed: 1}}, &rename(&1, "Clay Ltd"))

    message = failed(fn -> assert_unchanged(world, &rename(&1, "Mud Ltd")) end)
    assert message =~ "MishkaCommerce.Store.StoreProfile changed"
    assert message =~ ~s(legal_name "Clay Ltd" -> "Mud Ltd")
  end

  test "a row made and one gone are counted apart", %{world: world} do
    %{site: site} = create_and_open()
    more = put_in(world.stores[:third], %{site: site})

    assert failed(fn ->
             assert_unchanged(more, fn world ->
               Ash.Seed.seed!(StoreProfile, %{site_id: site.id, order_prefix: "TST"})
               world
             end)
           end) =~ "made: 1"

    gone = fn world ->
      StoreProfile |> Ash.read_one!(tenant: site.id, authorize?: false) |> remove()
      world
    end

    assert_changes(more, %{StoreProfile => %{gone: 1}}, gone)
  end

  defp create_and_open, do: %{site: MishkaCmsCore.Test.Factory.create_site!()}

  defp remove(%{id: id}) do
    MishkaCommerce.Repo.delete_all(from(row in StoreProfile, where: row.id == ^id))
  end

  test "a job waits with its arguments", %{world: world} do
    act(world, "sends a parcel", fn _world -> Oban.insert(Parcel.new(%{order: 7})) end)
    |> assert_job(Parcel)
    |> assert_job(Parcel, %{order: 7})

    assert failed(fn -> assert_job(world, Parcel, %{order: 8}) end) =~ "No job of"
  end

  test "a step is held to its number of queries", %{world: world} do
    look = fn world -> act(world, "looks", &profile/1) end
    assert_queries(world, 1, look)
    assert failed(fn -> assert_queries(world, 0, look) end) =~ "made 1 queries"
  end
end
