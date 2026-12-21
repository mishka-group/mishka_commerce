# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.SidebarMenu do
  @moduledoc """
  Commerce's entries of the admin sidebar, a `"sidebar:menus"` plugin (`MishkaCmsCore.Sidebar`): each
  area's own (`c:MishkaCommerce.Area.menu/0`), checked together while this compiles.

  An entry says who may open its page, and the page asks here, so a permission is written once:

      on_mount {MishkaCmsCore.LiveUserAuth,
                {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.settings")}}
  """

  use MishkaInstaller.Event.Hook, event: "sidebar:menus", initial: %{priority: 60}

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Sidebar
  alias MishkaCmsCore.Sidebar.Item
  alias MishkaCommerce.Areas

  @items Areas.menu() |> Enum.map(&Map.put(&1, :extension, :mishka_commerce)) |> Sidebar.items!()

  @doc "Every entry of Commerce."
  @spec items() :: [Item.t()]
  def items, do: @items

  @doc "The permissions declared for the page `key`."
  @spec permissions(String.t()) :: [AccessPermissions.requirement()]
  def permissions(key), do: Sidebar.permissions(@items, key)

  @impl true
  def call(%{items: items} = data), do: {:reply, %{data | items: items ++ @items}}
end
