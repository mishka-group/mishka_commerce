# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.ProvisionTest do
  use MishkaCommerce.DataCase, async: true

  alias MishkaCmsCore.Install.Seeds
  alias MishkaCommerce.{EventLog, Events, Provision, Test}
  alias MishkaCommerce.Store.StoreProfile

  setup do
    %{
      site: create_site!(name: "Kiln and Co. #{System.unique_integer([:positive])}"),
      master: create_user_with_permissions!(["*"])
    }
  end

  defp profiles(site), do: Ash.read!(StoreProfile, tenant: site.id, authorize?: false)

  test "a site's admin may set up their own site only, holding the site's permission", %{
    site: site
  } do
    admin = create_user_with_permissions!([Provision.required()], site_id: site.id)
    clerk = create_user_with_permissions!(["admin:dashboard:commerce:*"], site_id: site.id)

    assert {:error, _sentence} = Provision.ensure!(site.id, %{}, actor: clerk)
    assert {:error, _sentence} = Provision.ensure!(create_site!().id, %{}, actor: admin)
    assert profiles(site) == []
    assert {:ok, %{store: :created}} = Provision.ensure!(site.id, %{}, actor: admin)
  end

  test "the plugins are told of a new store once", %{site: site, master: master} do
    created = Events.store_created()
    Test.hear(%{site: site}, created)
    assert {:ok, %{store: :created}} = Provision.ensure!(site.id, %{}, actor: master)
    assert_receive {:heard, ^created, %{store: %StoreProfile{site_id: site_id}}}
    assert site_id == site.id

    assert {:ok, %{store: :kept}} = Provision.ensure!(site.id, %{}, actor: master)
    refute_received {:heard, ^created, _payload}
  end

  test "a plugin may refuse the store, and no profile is written", %{site: site, master: master} do
    test = self()

    Test.answer(%{site: site}, Events.store_before_create(), fn %{store: store} ->
      send(test, {:asked, store})
      {:refuse, "No more stores."}
    end)

    assert {:error, "No more stores."} = Provision.ensure!(site.id, %{}, actor: master)
    assert_received {:asked, %{site_id: site_id, order_prefix: "KIL"}}
    assert site_id == site.id
    assert profiles(site) == []
  end

  test "orders start with the first letters and digits of the site", %{master: master} do
    site = create_site!(name: "b-4 you")
    Provision.ensure!(site.id, %{}, actor: master)
    assert [%{order_prefix: "B4Y"}] = profiles(site)
  end

  test "who set the store up is in its history", %{site: site, master: master} do
    Provision.ensure!(site.id, %{}, actor: master)

    assert [%{action: :install, actor_id: actor_id, site_id: site_id}] =
             EventLog
             |> Ash.read!(actor: master)
             |> Enum.filter(&(&1.site_id == site.id))

    assert {actor_id, site_id} == {master.id, site.id}
  end

  test "the seed's two parts are offered, and samples only in development" do
    assert [%{parts: parts}] = Enum.filter(Seeds.plugins(:dev), &(&1.key == "mishka_commerce"))
    assert Enum.map(parts, & &1.id) == ["pages", "samples"]

    assert [%{parts: parts}] = Enum.filter(Seeds.plugins(:prod), &(&1.key == "mishka_commerce"))
    assert Enum.map(parts, & &1.id) == ["pages"]
  end
end
