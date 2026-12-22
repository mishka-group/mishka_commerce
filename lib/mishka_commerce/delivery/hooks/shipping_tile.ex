# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Hooks.ShippingTile do
  @moduledoc "The tile that leads from Settings to Shipping (`MishkaCommerceWeb.Parts.Delivery.SetupTile`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.settings_sections(),
    key: "shipping_tile",
    label: gettext_noop("Shipping"),
    summary: gettext_noop("Where the store delivers, and what a delivery costs."),
    order: 6,
    area: "setup",
    render: {MishkaCommerceWeb.Parts.Delivery.SetupTile, :tile},
    permissions: ["admin:dashboard:commerce:delivery"]
end
