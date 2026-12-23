# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.ProvisionNodeTest do
  # Not async: the installer's own record of a site is a setting, which a process of the node reads
  # back.
  use MishkaCommerce.DataCase, async: false

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Stock
  import MishkaCommerce.Test.World, except: [store: 2]

  alias MishkaCmsCore.Install.{DoctorChecks, Extensions}
  alias MishkaCmsCore.Runtime.Page
  alias MishkaCmsCore.Runtime.States.SettingsState
  alias MishkaCommerce.{Provision, Test}
  alias MishkaCommerce.Store.StoreProfile
  alias MishkaCommerce.Storefront.Pages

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

  test "a site's doctor finds a store with no details and makes them again", %{
    site: site,
    master: master
  } do
    [check | _others] = checks(site, master)

    assert {:problems, [%{id: "missing"}]} = check.run.(site.id, master)
    assert {:ok, _sentence} = check.repair.run.(site.id, master, nil)
    assert check.run.(site.id, master) == :ok
  end

  test "the doctor finds a page of the shop that is gone and makes it again", %{
    site: site,
    master: master
  } do
    Provision.ensure!(site.id, %{}, actor: master)
    check = site |> checks(master) |> Enum.find(&(&1.id == "shop_pages"))
    assert check.run.(site.id, master) == :ok

    %{page: page} = Enum.find(Pages.all(site.id), &(&1.record == "commerce:shop"))

    Page
    |> Ash.get!(page.id, action: :master_get, authorize?: false)
    |> Ash.destroy!(action: :master_destroy, authorize?: false)

    assert {:problems, [%{id: "commerce:shop"} = problem]} = check.run.(site.id, master)
    assert {:ok, _sentence} = check.repair.run.(site.id, master, problem)
    assert check.run.(site.id, master) == :ok
  end

  test "the doctor finds a number of the stock that its log does not come to, and sets it right",
       %{
         site: site,
         master: master
       } do
    world = world() |> MishkaCommerce.Test.World.store(:tea) |> live(:tea) |> stocked(:tea, 4)
    [_profile, check | _others] = checks(%{site | id: site_id(world)}, master)
    assert check.run.(site_id(world), master) == :ok

    [level] =
      Ash.read!(MishkaCommerce.Stock.StockLevel, tenant: site_id(world), authorize?: false)

    Ash.Seed.update!(level, %{on_shelf: 6, held: 1})

    assert {:problems, [%{id: id, text: text}]} = check.run.(site_id(world), master)
    assert id == level.id and text =~ variant(world, :tea).sku
    assert {:ok, _sentence} = check.repair.run.(site_id(world), master, id)
    assert check.run.(site_id(world), master) == :ok
    assert_stock(world, :tea, on_shelf: 6, held: 0)
  end

  defp checks(site, actor) do
    seed = %{app: :mishka_commerce, site_id: site.id, actor: actor, checks: []}
    MishkaInstaller.Event.Hook.call(DoctorChecks.event(), seed).checks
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
