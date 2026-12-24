# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.AreasTest do
  use ExUnit.Case, async: true

  alias MishkaCmsCore.Sidebar
  alias MishkaCommerce.Areas
  alias MishkaCommerceWeb.{Routes, SidebarMenu}

  # The table "The menu" of issue #3: the entries under Commerce in their order, each with those under it.
  @table [
    {"commerce.overview", ~w(commerce.live commerce.reports)},
    {"commerce.orders", ~w(commerce.fulfilment commerce.returns commerce.carts)},
    {"commerce.products", ~w(commerce.collections commerce.stock)},
    {"commerce.customers", ~w(commerce.segments)},
    {"commerce.discounts", []},
    {"commerce.shipping", []},
    {"commerce.payments", ~w(commerce.tax commerce.payouts)},
    {"commerce.storefront", ~w(commerce.languages commerce.emails)},
    {"commerce.extend", ~w(commerce.flow commerce.rules commerce.fields commerce.developers)},
    {"commerce.settings", ~w(commerce.stores commerce.plan)}
  ]

  # It still names Commerce as its parent, though the page it belongs under is there now (`TODO.md`).
  @before_its_parent ["commerce.flow"]

  test "there are the 17 areas of the plan" do
    assert length(Areas.all()) == 17
  end

  test "no visitor's page is a LiveView of ours" do
    refute Enum.any?(Routes.routes(:public), &(elem(&1, 0) == :live))
  end

  test "each admin page has an entry that says who may open it, and each entry a page" do
    pages =
      for {:live, path, module, _action} <- Routes.routes(:admin),
          do: {"/admin/dashboard" <> path, module}

    {links, opened_from_one} = Enum.split_with(SidebarMenu.items(), &(&1.nav != false))
    linked = Enum.uniq_by(links, & &1.path)
    modules = Enum.map(linked ++ opened_from_one, & &1.module)

    assert Enum.sort(modules) == pages |> Enum.map(&elem(&1, 1)) |> Enum.uniq() |> Enum.sort()
    for %{path: path, module: module} <- linked, do: assert({path, module} in pages)

    for %{mark: mark} <- opened_from_one,
        do: assert(mark in Enum.map(links, & &1.key))

    for %{key: key} <- SidebarMenu.items(), do: assert(SidebarMenu.permissions(key) != [])
  end

  test "every entry has the parent and the place the menu of the plan gives it" do
    links = Enum.filter(SidebarMenu.items(), & &1.nav)

    menu = for key <- under(links, "commerce"), do: {key, under(links, key)}

    assert menu == Enum.flat_map(@table, &built(&1, Enum.map(links, fn link -> link.key end)))
  end

  # The core up to 0.0.10 hides an entry whose parent the reader may not open; the next one moves it up.
  test "who may open Stock and not Products opens the page, and has it under Commerce" do
    stock = Enum.find(SidebarMenu.items(), &(&1.key == "commerce.stock"))
    permissions = ["admin:dashboard:commerce:stock"]

    assert Sidebar.visible_to?(stock, reader(permissions))
    refute "commerce.products" in keys(permissions)

    core = :mishka_cms_core |> Application.spec(:vsn) |> to_string()

    case Version.compare(core, "0.0.10") do
      :gt -> assert keys(permissions) == ["commerce", "commerce.stock"]
      _released -> assert keys(permissions) == ["commerce"]
    end
  end

  test "the sidebar shows Commerce with its pages to a holder of any of its permissions, and to nobody else" do
    assert keys(["admin:dashboard:commerce:order"]) == [
             "commerce",
             "commerce.orders",
             "commerce.overview"
           ]

    assert keys(["admin:dashboard:commerce:settings"]) == [
             "commerce",
             "commerce.rules",
             "commerce.settings"
           ]

    assert keys(["admin:dashboard:blog:post"]) == []
  end

  defp under(links, parent) do
    links
    |> Enum.filter(&(&1.parent == parent))
    |> Enum.sort_by(&{&1.order, &1.key})
    |> Enum.map(& &1.key)
  end

  defp built({key, children}, links) do
    early = for child <- children, child in links, child in @before_its_parent, do: {child, []}
    under = for child <- children, child in links, child not in @before_its_parent, do: child

    if key in links, do: early ++ [{key, under}], else: early
  end

  defp reader(permissions),
    do: %{site_id: Ash.UUID.generate(), permissions: Enum.map(permissions, &%{name: &1})}

  defp keys(permissions) do
    permissions
    |> reader()
    |> Sidebar.menu()
    |> inspect(limit: :infinity, printable_limit: :infinity)
    |> then(&Regex.scan(~r/key: "(commerce[a-z._]*)"/, &1, capture: :all_but_first))
    |> List.flatten()
    |> Enum.uniq()
    |> Enum.sort()
  end
end
