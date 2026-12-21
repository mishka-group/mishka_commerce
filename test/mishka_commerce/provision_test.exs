# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.ProvisionTest do
  # Not async: the installer's own record of a site is a setting, which a process of the node reads
  # back.
  use MishkaCommerce.DataCase, async: false

  alias MishkaCmsCore.Install.{DoctorChecks, Extensions, Seeds}
  alias MishkaCmsCore.Runtime.States.SettingsState
  alias MishkaCommerce.{EventLog, Provision, Test}
  alias MishkaCommerce.Store.StoreProfile

  setup do
    site = create_site!(name: "Kiln and Co.")
    on_exit(fn -> SettingsState.delete(site.id, "mishka_commerce.installed") end)
    %{site: site, master: create_user_with_permissions!(["*"])}
  end

  defp profiles(site), do: Ash.read!(StoreProfile, tenant: site.id, authorize?: false)

  test "the installer makes a site a store, and a second time changes nothing", %{
    site: site,
    master: master
  } do
    assert {:ok, %{store: :created, version: <<_, _::binary>>}} =
             Extensions.install(site.id, "mishka_commerce", %{}, master)

    assert Extensions.installed?(site.id, :mishka_commerce)

    assert [%{state: :setting_up, currency: "USD", order_prefix: "KIL"} = profile] =
             profiles(site)

    assert {:ok, %{store: :kept, permissions: []}} =
             Extensions.install(site.id, "mishka_commerce", %{}, master)

    assert profiles(site) == [profile]
  end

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

  test "a site's doctor finds a store with no details and makes them again", %{
    site: site,
    master: master
  } do
    [check] = checks(site, master)

    assert {:problems, [%{id: "missing"}]} = check.run.(site.id, master)
    assert {:ok, _sentence} = check.repair.run.(site.id, master, nil)
    assert check.run.(site.id, master) == :ok
  end

  defp checks(site, actor) do
    seed = %{app: :mishka_commerce, site_id: site.id, actor: actor, checks: []}
    MishkaInstaller.Event.Hook.call(DoctorChecks.event(), seed).checks
  end

  test "the seed's two parts are offered, and samples only in development" do
    assert [%{parts: parts}] = Enum.filter(Seeds.plugins(:dev), &(&1.key == "mishka_commerce"))
    assert Enum.map(parts, & &1.id) == ["pages", "samples"]

    assert [%{parts: parts}] = Enum.filter(Seeds.plugins(:prod), &(&1.key == "mishka_commerce"))
    assert Enum.map(parts, & &1.id) == ["pages"]
  end

  test "a paused store says so in the sidebar, to who may open its settings", %{
    site: site,
    master: master
  } do
    Provision.ensure!(site.id, %{}, actor: master)
    store = %{site: site}
    keeper = Test.actor(store, ["admin:dashboard:commerce:settings"])

    assert lines(keeper) == []

    [profile] = profiles(site)
    Ash.Seed.update!(profile, %{state: :paused})
    MishkaCmsCore.Layouts.SidebarStatus.changed(site.id)
    assert ["commerce-paused"] = lines(keeper)
    assert lines(Test.actor(store, :packer)) == []
    assert lines(master) == []
  end

  defp lines(user) do
    seed = %{lines: [], checked: false, current_user: user}

    Enum.map(
      MishkaCommerce.Hooks.SidebarStatus.call(seed) |> elem(1) |> Map.fetch!(:lines),
      & &1.id
    )
  end
end
