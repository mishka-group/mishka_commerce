# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Area do
  @moduledoc """
  The delivery area: zones and their rates, pickup places, the store's own delivery and its boxes. Fulfilment and
  shipments join it later.
  """

  @behaviour MishkaCommerce.Area

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.{Delivery, Settings}
  alias MishkaCommerceWeb.Live.Admin.Dashboard.{Shipping, ShippingZone}

  @names ["admin:dashboard:commerce:delivery"]

  @impl true
  def topics, do: ["shipping"]

  @impl true
  def plugins, do: [Delivery.Hooks.ShippingTile, Delivery.Hooks.Needs]

  @impl true
  def routes(:admin) do
    [
      {:live, "/commerce/shipping", Shipping.Index, :index},
      {:live, "/commerce/shipping/zones/:id", ShippingZone.Index, :index}
    ]
  end

  def routes(_type), do: []

  @impl true
  def menu do
    [
      %{
        key: "commerce.shipping",
        label: gettext_noop("Shipping"),
        path: "/admin/dashboard/commerce/shipping",
        module: Shipping.Index,
        parent: "commerce",
        order: 111,
        permissions: @names
      },
      %{
        key: "commerce.zone",
        label: gettext_noop("One shipping zone"),
        path: "/admin/dashboard/commerce/shipping/zones/:id",
        module: ShippingZone.Index,
        parent: "commerce",
        nav: false,
        mark: "commerce.shipping",
        permissions: @names
      }
    ]
  end

  @impl true
  def samples, do: [Delivery.Samples]

  @impl true
  def settings do
    [
      switch(
        :pickup,
        true,
        gettext_noop("Offer pickup at the shop"),
        gettext_noop(
          "A free choice at the delivery step for a buyer at home. The order is packed and waits at the place."
        )
      ),
      switch(
        :live_prices,
        false,
        gettext_noop("Ask the courier for the price of each cart"),
        gettext_noop("Shown next to your own rates. The delivery step may take a little longer.")
      ),
      switch(
        :show_takes,
        true,
        gettext_noop("Show when it arrives"),
        gettext_noop("On the product page and in the cart, from the first rate at home.")
      ),
      switch(
        :same_day,
        true,
        gettext_noop("Same-day sending before 14:00"),
        gettext_noop("A paid order before 14:00, store time, is promised to leave today.")
      ),
      switch(
        :free_line,
        true,
        gettext_noop("Show how far the free delivery is"),
        gettext_noop("A cart says how much is missing for a free delivery at home.")
      )
    ]
  end

  defp switch(name, default, label, description) do
    Settings.define(Delivery.key(name), :boolean,
      default: default,
      permission: ["admin:api:commerce:delivery" | @names],
      label: label,
      description: description
    )
  end
end
