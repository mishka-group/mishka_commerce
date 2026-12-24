# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Area do
  @moduledoc """
  What is on the shelf, what is held and what is on its way (`MishkaCommerce.Stock`), with the Stock page, its
  rules and the samples of the three stores.
  """

  @behaviour MishkaCommerce.Area

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Settings
  alias MishkaCommerce.Stock.Hooks
  alias MishkaCommerceWeb.Live.Admin.Dashboard.Stock.Index

  @names ["admin:dashboard:commerce:stock", "admin:dashboard:commerce:catalogue"]

  @impl true
  def plugins, do: [Hooks.Needs]

  @impl true
  def settings do
    [
      Settings.define("commerce.stock.hold_minutes", :integer,
        default: 15,
        min: 5,
        max: 180,
        label: gettext_noop("Hold units at the checkout for")
      ),
      Settings.define("commerce.stock.say_few_left", :boolean,
        default: true,
        label: gettext_noop("Say \"few left\" when a variant is low")
      ),
      Settings.define("commerce.stock.low_email", :boolean,
        default: true,
        label: gettext_noop("Email me when a variant gets low")
      ),
      Settings.define("commerce.stock.hide_sold_out", :boolean,
        default: false,
        label: gettext_noop("Take a sold out product off the site")
      )
    ]
  end

  @impl true
  def routes(:admin), do: [{:live, "/commerce/stock", Index, :index}]
  def routes(_type), do: []

  @impl true
  def menu do
    [
      %{
        key: "commerce.stock",
        label: gettext_noop("Stock"),
        path: "/admin/dashboard/commerce/stock",
        module: Index,
        parent: "commerce.products",
        order: 60,
        permissions: @names
      }
    ]
  end

  @impl true
  def samples, do: [MishkaCommerce.Stock.Samples]
end
