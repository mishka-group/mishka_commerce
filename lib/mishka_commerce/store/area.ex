# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Area do
  @moduledoc """
  What a site is as a store, with its Overview and its Settings. The sidebar's Commerce row is declared
  here, and every other area's entries sit under it.
  """

  @behaviour MishkaCommerce.Area

  use Gettext, backend: MishkaCmsCore.Gettext

  @impl true
  def plugins, do: [MishkaCommerce.Store.Hooks.DetailsSection]

  @impl true
  def routes(:admin) do
    [
      {:live, "/commerce", MishkaCommerceWeb.Live.Admin.Dashboard.Overview.Index, :index},
      {:live, "/commerce/settings", MishkaCommerceWeb.Live.Admin.Dashboard.Settings.Index, :index}
    ]
  end

  def routes(_type), do: []

  @impl true
  def topics, do: ["views"]

  # The Overview comes before the row it shares its path with, so the sidebar marks the page itself.
  @impl true
  def menu do
    [
      %{
        key: "commerce.overview",
        label: gettext_noop("Overview"),
        path: "/admin/dashboard/commerce",
        module: MishkaCommerceWeb.Live.Admin.Dashboard.Overview.Index,
        parent: "commerce",
        order: 10,
        permissions: ["admin:dashboard:commerce:order"]
      },
      %{
        key: "commerce.settings",
        label: gettext_noop("Settings"),
        path: "/admin/dashboard/commerce/settings",
        module: MishkaCommerceWeb.Live.Admin.Dashboard.Settings.Index,
        parent: "commerce",
        order: 170,
        permissions: ["admin:dashboard:commerce:settings"]
      },
      %{
        key: "commerce",
        label: gettext_noop("Commerce"),
        icon: "hero-shopping-cart",
        path: "/admin/dashboard/commerce",
        module: MishkaCommerceWeb.Live.Admin.Dashboard.Overview.Index,
        group: "plugins",
        order: 40,
        phone_menu: true,
        permissions: [{:under, "admin:dashboard:commerce"}],
        credit_name: "Mishka Commerce",
        credit_url: "https://mishka.tools/cms/extensions/commerce"
      }
    ]
  end
end
