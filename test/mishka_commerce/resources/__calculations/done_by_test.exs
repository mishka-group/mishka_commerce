# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Calculations.DoneByTest do
  use MishkaCommerce.DataCase, async: true

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCommerce.Buyers.Changes.Happened
  alias MishkaCommerce.Buyers.CustomerEvent
  alias MishkaCommerce.Resources.Calculations.DoneBy
  alias MishkaCommerce.Test

  @moduletag :store
  @commerce "admin:dashboard:commerce:*"

  setup do
    %{site: %{id: site_id}} = store = Test.store()
    other = Test.store()

    named =
      store
      |> Test.actor([])
      |> Ash.Changeset.for_update(:update, %{name: "Nadia Rahimi"}, authorize?: false)
      |> Ash.update!()

    done = %{
      named: named,
      unnamed: Test.actor(store, []),
      master: Test.actor(store, :master),
      elsewhere: Test.actor(other, [@commerce, "admin:dashboard:user"])
    }

    %{store: store, other: other, site_id: site_id, done: done}
  end

  defp told(%{done: done, site_id: site_id}, reader) do
    told = done |> Map.values() |> Enum.map(&{&1.id, site_id}) |> DoneBy.told(reader)
    Map.new(done, fn {key, %{id: id}} -> {key, told[{id, site_id}]} end)
  end

  defp email(person), do: to_string(person.email)

  test "staff who may not read the users are told names and no email", %{store: store} = given do
    keeper = Test.actor(store, ["admin:dashboard:commerce:customer"])
    owner = Test.actor(store, :owner)

    for reader <- [keeper, owner, nil] do
      assert told(given, reader) == %{
               named: "Nadia Rahimi",
               unnamed: :colleague,
               master: :platform,
               elsewhere: :platform
             }
    end
  end

  test "a store's admin is told the emails of the store's own people and of nobody else",
       %{store: store, done: done} = given do
    assert told(given, Test.actor(store, [@commerce, "admin:dashboard:user"])) == %{
             named: "Nadia Rahimi",
             unnamed: email(done.unnamed),
             master: :platform,
             elsewhere: :platform
           }
  end

  test "an admin of another store is told no email of this one's", %{other: other} = given do
    reader = Test.actor(other, ["*"])
    assert %{unnamed: :colleague, master: :platform} = told(given, reader)
  end

  test "a master is told who it was, on every page and in one store",
       %{store: store, site_id: site_id, done: done} = given do
    master = Test.actor(store, :master)

    for reader <- [master, AdminSite.acting(master, site_id)] do
      assert told(given, reader) == %{
               named: "Nadia Rahimi",
               unnamed: email(done.unnamed),
               master: email(done.master),
               elsewhere: email(done.elsewhere)
             }
    end
  end

  test "nobody and an account that is gone are left out", %{site_id: site_id} do
    assert DoneBy.told([{nil, site_id}, {Ash.UUIDv7.generate(), site_id}], nil) == %{}
  end

  test "a whole list is one query", %{store: store, site_id: site_id, done: done} do
    reader = Test.actor(store, :owner)
    rows = for _row <- 1..10, {_who, %{id: id}} <- done, do: {id, site_id}
    {_told, count} = Test.queries(fn -> DoneBy.told(rows, reader) end)
    assert count == 1
  end

  test "a history is told by who reads it", %{store: store, site_id: site_id, done: done} do
    keeper = Test.actor(store, ["admin:dashboard:commerce:customer"])
    as = [tenant: site_id, actor: keeper]
    mara = MishkaCommerce.create_customer!(%{name: "Mara", email: "mara@example.com"}, as)
    {:ok, _line} = Happened.write(mara, :noted, %{}, done.unnamed.id)

    assert writer(mara, as) == :colleague
    assert writer(mara, tenant: site_id, actor: Test.actor(store, :master)) == email(done.unnamed)
  end

  defp writer(%{id: id}, opts) do
    CustomerEvent
    |> Ash.Query.for_read(:of_customer, %{customer_id: id}, opts)
    |> Ash.read!()
    |> Enum.find_value(&(&1.kind == :noted && &1.done_by))
  end
end
