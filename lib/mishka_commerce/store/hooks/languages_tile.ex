# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Hooks.LanguagesTile do
  @moduledoc """
  Where the languages stand, under "Set up elsewhere" of the Settings page (`MishkaCommerceWeb.Parts.Store.SetupTile`).
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.settings_sections(),
    key: "store_languages",
    label: gettext_noop("Languages"),
    summary: gettext_noop("Which languages and currencies the shop shows."),
    order: 60,
    area: "setup",
    render: {MishkaCommerceWeb.Parts.Store.SetupTile, :languages},
    permissions: ["admin:dashboard:commerce:storefront"]
end
