# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.ActivityTest do
  # Not async: the source is put on the node's list of sources.
  use MishkaCommerce.DataCase, async: false

  alias MishkaCmsCore.Activity.Query
  alias MishkaCmsCore.Test.Installer
  alias MishkaCommerce.Buyers.{Activity, Customer, CustomerEvent}
  alias MishkaCommerce.Test

  @resource to_string(Customer)

  setup do
    Installer.register!(Activity, "activity:sources", %{})
    store = Test.store()
    %{store: store, owner: [tenant: store.site.id, actor: Test.actor(store, :owner)]}
  end

  defp customer(opts, name \\ "Mara Voss") do
    email = String.replace(String.downcase(name), " ", ".") <> "@example.com"
    MishkaCommerce.create_customer!(%{name: name, email: email}, opts)
  end

  defp read(store, more \\ %{}),
    do: %{site_id: store.site.id, resources: [@resource]} |> Map.merge(more) |> Query.page()

  test "what the staff did is in the log with who did it and a link, and never whose name", %{
    store: store,
    owner: owner
  } do
    mara = customer(owner)
    MishkaCommerce.block_customer!(mara, "Three refused", owner)

    assert [blocked, added] = read(store)
    assert %{action: :blocked, severity: :warn, link: link, user_id: user_id} = blocked
    assert %{action: :added, severity: :info} = added
    assert link == "/admin/dashboard/commerce/customers/" <> mara.id
    assert user_id == owner[:actor].id

    for entry <- [blocked, added], word <- ["Mara", "mara.voss", "Three refused"] do
      refute inspect(entry) =~ word
    end
  end

  test "another store's entries, and a reader who may not see customers, get none", %{
    store: store,
    owner: owner
  } do
    customer(owner)
    assert [] = read(Test.store())
    assert [] = Query.page(%{site_id: store.site.id, resources: ["Elixir.MishkaCommerce.Other"]})
  end

  test "the log is searched by its sentences, and never by a customer's own words", %{
    store: store,
    owner: owner
  } do
    mara = customer(owner)
    MishkaCommerce.block_customer!(mara, "Three refused", owner)

    assert [%{action: :blocked}] = read(store, %{search: "blocked"})
    assert [] = read(store, %{search: "mara"})
    assert [%{action: :blocked}] = read(store, %{severity: "warn"})
    assert [%{action: :added}] = read(store, %{severity: "info"})
    assert [_two, _rows] = read(store, %{about_id: mara.id})
    assert [] = read(store, %{about_id: customer(owner, "Ada Whitfield").id, severity: "warn"})
  end

  test "every kind has a sentence" do
    assert length(Activity.sentences()) == length(CustomerEvent.kinds())
    for {_action, words} <- Activity.sentences(), do: assert(String.length(words) > 5)
  end
end
