# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Hooks.RulesSection do
  @moduledoc "The rules the areas define, on the Settings page (`MishkaCommerceWeb.Parts.Store.Rules`). It comes with the first rule."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.settings_sections(),
    key: "store_rules",
    label: gettext_noop("Rules of the store"),
    summary: gettext_noop("What the shop does by itself."),
    order: 30,
    area: "main",
    component: MishkaCommerceWeb.Parts.Store.Rules,
    permissions: ["admin:dashboard:commerce:settings"]

  @impl true
  def shown?(_context), do: MishkaCommerce.Store.Rule.groups() != []
end
