# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.AreasTest do
  use ExUnit.Case, async: true

  alias MishkaCmsCore.Sidebar
  alias MishkaCommerce.Areas
  alias MishkaCommerceWeb.{Routes, SidebarMenu}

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

  test "the sidebar shows Commerce with its pages to a holder of any of its permissions, and to nobody else" do
    assert keys(["admin:dashboard:commerce:order"]) == ["commerce", "commerce.overview"]
    assert keys(["admin:dashboard:commerce:settings"]) == ["commerce", "commerce.settings"]
    assert keys(["admin:dashboard:blog:post"]) == []
  end

  defp keys(permissions) do
    user = %{site_id: Ash.UUID.generate(), permissions: Enum.map(permissions, &%{name: &1})}

    user
    |> Sidebar.menu()
    |> inspect(limit: :infinity, printable_limit: :infinity)
    |> then(&Regex.scan(~r/key: "(commerce[a-z._]*)"/, &1, capture: :all_but_first))
    |> List.flatten()
    |> Enum.uniq()
    |> Enum.sort()
  end
end
