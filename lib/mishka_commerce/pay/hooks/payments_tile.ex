# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Hooks.PaymentsTile do
  @moduledoc """
  "Payments" and "Tax" under "Set up elsewhere" of the Settings page (`MishkaCommerceWeb.Parts.Pay.SetupTiles`).
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.settings_sections(),
    key: "payments_tile",
    label: gettext_noop("Payments"),
    summary: gettext_noop("Which providers take the money, and whether tax is collected."),
    order: 5,
    area: "setup",
    render: {MishkaCommerceWeb.Parts.Pay.SetupTiles, :tiles},
    permissions: ["admin:dashboard:commerce:payment"]
end
