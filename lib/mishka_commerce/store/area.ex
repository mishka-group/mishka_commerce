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

  alias MishkaCommerce.Settings
  alias MishkaCommerce.Store.Hooks

  @storefront ["admin:dashboard:commerce:storefront", "admin:api:commerce:storefront"]

  @impl true
  def plugins do
    [
      Hooks.DetailsSection,
      Hooks.NumbersSection,
      Hooks.RulesSection,
      Hooks.LanguagesTile,
      Hooks.PlanSection,
      Hooks.RolesSection,
      Hooks.ChangesSection,
      Hooks.PauseSection
    ]
  end

  @impl true
  def routes(:admin) do
    [
      {:live, "/commerce", MishkaCommerceWeb.Live.Admin.Dashboard.Overview.Index, :index},
      {:live, "/commerce/settings", MishkaCommerceWeb.Live.Admin.Dashboard.Settings.Index,
       :index},
      {:live, "/commerce/languages", MishkaCommerceWeb.Live.Admin.Dashboard.Languages.Index,
       :index}
    ]
  end

  def routes(_type), do: []

  @impl true
  def topics, do: ["views"]

  @impl true
  def samples, do: [MishkaCommerce.Store.Samples]

  @doc """
  The store's own settings, all of the page Languages and currencies, so who keeps the storefront sets them. What an
  area does by itself is a rule of its own area (`MishkaCommerce.Store.Rule`).
  """
  @impl true
  def settings do
    [
      Settings.define("commerce.languages.hidden", :list,
        default: [],
        permission: @storefront,
        items: true,
        label: gettext_noop("Languages the shop does not show")
      ),
      Settings.define("commerce.languages.say_charged", :boolean,
        default: true,
        permission: @storefront,
        label: gettext_noop("Say which currency is charged"),
        description:
          gettext_noop("\"You pay in\" next to the total in the cart and the checkout.")
      ),
      Settings.define("commerce.languages.round_shown", :boolean,
        default: true,
        permission: @storefront,
        label: gettext_noop("Round the shown prices"),
        description: gettext_noop("So a visitor sees a neat price and not one with odd cents.")
      ),
      Settings.define("commerce.languages.provider_rates", :boolean,
        default: true,
        permission: @storefront,
        label: gettext_noop("Take the rates from the provider each day"),
        description: gettext_noop("Off means you type the rates yourself.")
      )
    ]
  end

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
        key: "commerce.languages",
        label: gettext_noop("Languages and currencies"),
        path: "/admin/dashboard/commerce/languages",
        module: MishkaCommerceWeb.Live.Admin.Dashboard.Languages.Index,
        parent: "commerce",
        order: 130,
        permissions: ["admin:dashboard:commerce:storefront"]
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
