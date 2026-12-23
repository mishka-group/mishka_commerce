# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.FormStoreTest do
  use MishkaCommerce.DataCase, async: true

  alias MishkaCommerce.Helpers.{FormStore, StoreField}
  alias MishkaCommerce.Test

  test "a person saves for their own store, a master for the one they look at or name" do
    assert FormStore.of(nil, %{site_id: "a"}) == {:ok, "a"}
    assert FormStore.of("a", %{site_id: "a"}) == {:ok, "a"}
    assert FormStore.of("b", %{site_id: nil}) == {:ok, "b"}
    assert FormStore.of(nil, %{site_id: nil}) == {:ok, nil}
    assert FormStore.of("b", %{site_id: "a"}) == :error
  end

  test "a resource without a table is filled for the store its reader acts in, and for no other" do
    query = Ash.Query.new(MishkaCommerce.Pay.WayRow)

    filled = fn tenant, actor ->
      query
      |> Ash.Query.set_tenant(tenant)
      |> FormStore.fill(actor, fn _query, scope -> [scope] end)
    end

    assert filled.("b", %{site_id: nil}) ==
             Ash.DataLayer.Simple.set_data(Ash.Query.set_tenant(query, "b"), [
               [tenant: "b", actor: %{site_id: nil}]
             ])

    for {tenant, actor} <- [{"b", %{site_id: "a"}}, {nil, %{site_id: nil}}, {"b", nil}] do
      assert filled.(tenant, actor) ==
               Ash.DataLayer.Simple.set_data(Ash.Query.set_tenant(query, tenant), [])
    end
  end

  test "a form's currency is the page's, the record's, or the picked store's" do
    %{site: site} = Test.store()

    assert FormStore.currency(%{defaults: %{currency: "EUR"}}) == "EUR"
    assert FormStore.currency(%{form: %{data: %{currency: "KWD"}}}) == "KWD"
    assert FormStore.currency(%{field_values: %{site_id: site.id}}) == "USD"
    assert FormStore.currency(%{current_user: %{site_id: site.id}}) == "USD"
    assert FormStore.currency(%{current_user: %{site_id: nil}}) == nil
    assert FormStore.currency(%{field_values: %{site_id: Ash.UUID.generate()}}) == nil
  end

  test "the store picker offers a master the active stores, never a site that is none" do
    store = Test.store()
    not_a_store = create_site!()
    master = Test.actor(store, :master)

    ids =
      MishkaCmsCore.Runtime.Site
      |> StoreField.stores(%{current_user: master})
      |> Ash.read!(authorize?: false)
      |> Enum.map(& &1.id)

    assert store.site.id in ids
    refute not_a_store.id in ids
  end

  test "the store picker offers a store's own person and a stranger nothing of others" do
    store = Test.store()
    other = Test.store()

    for actor <- [Test.actor(other, ["admin:dashboard:commerce:settings"]), nil] do
      ids =
        MishkaCmsCore.Runtime.Site
        |> StoreField.stores(%{current_user: actor})
        |> Ash.read!(authorize?: false)
        |> Enum.map(& &1.id)

      refute store.site.id in ids
    end
  end

  test "a store the page handed stays, and a master on All stores picks one" do
    assert StoreField.handed?(%{defaults: %{site_id: "a"}})
    refute StoreField.handed?(%{defaults: %{site_id: nil}})
    refute StoreField.handed?(%{})
  end
end
