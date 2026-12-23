# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Permissions do
  @moduledoc """
  The permission names of Commerce, each written whole: one for each area of work, on the dashboard
  (`admin:dashboard:commerce:<area>`) and on the admin API (`admin:api:commerce:<area>`), and one for
  all of it. The first install of a site creates them (`MishkaCommerce.Provision`).

  Every resource asks for the names of its area through its policy fragment
  (`MishkaCommerce.Resources.Fragments`).

  `roles/0` are ready sets of them: a person is made a packer by giving them the names of that set.
  Nothing new is stored, until the core has roles of its own.

  `order` reads the orders, with the address and the email of the buyer. What is done to one asks for a name more: `order_move`
  brings it along the steps and holds it, `order_place` makes one by hand, also with the store credit of a customer, and
  `order_cancel` ends one. So a packer reads and moves, and spends and ends nothing. That an order goes on though money is
  missing is a decision about money: it asks for `payment`.

  Money leaves the store by `refund` alone. The area `payment` shows what waits on the Payments page, and giving it back
  asks for both names: so a bookkeeper, who has no `refund`, sees that money and cannot move it.
  """

  @areas [
    {:catalogue, "admin:dashboard:commerce:catalogue", "admin:api:commerce:catalogue",
     "Products, their variants and collections"},
    {:stock, "admin:dashboard:commerce:stock", "admin:api:commerce:stock",
     "Stock, its places and its moves"},
    {:order, "admin:dashboard:commerce:order", "admin:api:commerce:order",
     "Orders and carts with the buyer's address, and the overview of the shop"},
    {:order_move, "admin:dashboard:commerce:order_move", "admin:api:commerce:order_move",
     "Bring an order along its steps, hold it and release it"},
    {:order_place, "admin:dashboard:commerce:order_place", "admin:api:commerce:order_place",
     "Make an order by hand, also with a customer's store credit"},
    {:order_cancel, "admin:dashboard:commerce:order_cancel", "admin:api:commerce:order_cancel",
     "Cancel an order"},
    {:refund, "admin:dashboard:commerce:refund", "admin:api:commerce:refund",
     "Give money back to a buyer"},
    {:delivery, "admin:dashboard:commerce:delivery", "admin:api:commerce:delivery",
     "Packing, labels, shipments and delivery rates"},
    {:return, "admin:dashboard:commerce:return", "admin:api:commerce:return",
     "Returns buyers ask for"},
    {:customer, "admin:dashboard:commerce:customer", "admin:api:commerce:customer",
     "Buyers, their addresses, notes and store credit"},
    {:discount, "admin:dashboard:commerce:discount", "admin:api:commerce:discount",
     "Discounts and codes"},
    {:payment, "admin:dashboard:commerce:payment", "admin:api:commerce:payment",
     "Ways to pay, their keys, and tax"},
    {:payout, "admin:dashboard:commerce:payout", "admin:api:commerce:payout",
     "Money on its way to the store's bank"},
    {:storefront, "admin:dashboard:commerce:storefront", "admin:api:commerce:storefront",
     "What visitors see: the shop's pages, languages, search and emails"},
    {:settings, "admin:dashboard:commerce:settings", "admin:api:commerce:settings",
     "The store's details and rules"},
    {:extend, "admin:dashboard:commerce:extend", "admin:api:commerce:extend",
     "Plugins, order flow, rules and custom fields"},
    {:developer, "admin:dashboard:commerce:developer", "admin:api:commerce:developer",
     "API keys and webhooks"},
    {:store, "admin:dashboard:commerce:store", "admin:api:commerce:store",
     "The stores of this install: make, pause and close one"},
    {:plan, "admin:dashboard:commerce:plan", "admin:api:commerce:plan",
     "The plan and what it counts"},
    {:erase, "admin:dashboard:commerce:erase", "admin:api:commerce:erase",
     "Erase a buyer's personal data for good"}
  ]

  @everything [
    {"admin:dashboard:commerce:*", "The whole shop on the dashboard."},
    {"admin:api:commerce:*", "The whole shop over the admin API."}
  ]

  @roles [
    shop_manager: [
      "admin:dashboard:commerce:catalogue",
      "admin:dashboard:commerce:stock",
      "admin:dashboard:commerce:order",
      "admin:dashboard:commerce:order_move",
      "admin:dashboard:commerce:order_place",
      "admin:dashboard:commerce:order_cancel",
      "admin:dashboard:commerce:refund",
      "admin:dashboard:commerce:delivery",
      "admin:dashboard:commerce:return",
      "admin:dashboard:commerce:customer",
      "admin:dashboard:commerce:discount",
      "admin:dashboard:commerce:payout",
      "admin:dashboard:commerce:storefront",
      "admin:dashboard:commerce:settings"
    ],
    packer: [
      "admin:dashboard:commerce:stock",
      "admin:dashboard:commerce:order",
      "admin:dashboard:commerce:order_move",
      "admin:dashboard:commerce:delivery"
    ],
    support: [
      "admin:dashboard:commerce:order",
      "admin:dashboard:commerce:order_move",
      "admin:dashboard:commerce:order_place",
      "admin:dashboard:commerce:order_cancel",
      "admin:dashboard:commerce:refund",
      "admin:dashboard:commerce:return",
      "admin:dashboard:commerce:customer"
    ],
    bookkeeper: [
      "admin:dashboard:commerce:order",
      "admin:dashboard:commerce:payment",
      "admin:dashboard:commerce:payout"
    ]
  ]

  @typedoc "An area of work with a permission of its own."
  @type area ::
          :catalogue
          | :stock
          | :order
          | :order_move
          | :order_place
          | :order_cancel
          | :refund
          | :delivery
          | :return
          | :customer
          | :discount
          | :payment
          | :payout
          | :storefront
          | :settings
          | :extend
          | :developer
          | :store
          | :plan
          | :erase

  @doc "The areas of work, in the order a page lists them."
  @spec areas() :: [area()]
  def areas, do: Enum.map(@areas, &elem(&1, 0))

  @doc """
  The two names of `area`: the dashboard's, then the admin API's.

      MishkaCommerce.Permissions.names(:order)
      #=> ["admin:dashboard:commerce:order", "admin:api:commerce:order"]
  """
  @spec names(area()) :: [String.t()]
  for {area, dashboard, api, _description} <- @areas do
    def names(unquote(area)), do: [unquote(dashboard), unquote(api)]
  end

  @doc "Every name with its description, as an install creates them."
  @spec all() :: [{String.t(), String.t()}]
  def all do
    named =
      Enum.flat_map(@areas, fn {_area, dashboard, api, description} ->
        [{dashboard, description <> "."}, {api, description <> ", over the admin API."}]
      end)

    @everything ++ named
  end

  @doc "The ready sets, each a list of names."
  @spec roles() :: [{atom(), [String.t()]}]
  def roles, do: @roles
end
