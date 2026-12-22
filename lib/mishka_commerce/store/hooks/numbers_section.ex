# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Hooks.NumbersSection do
  @moduledoc "What the order numbers of a store look like, on its Settings page (`MishkaCommerceWeb.Parts.Store.Numbers`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.settings_sections(),
    key: "store_numbers",
    label: gettext_noop("Order numbers"),
    summary: gettext_noop("What the numbers of the orders start with, and which one is next."),
    order: 20,
    area: "main",
    component: MishkaCommerceWeb.Parts.Store.Numbers,
    permissions: ["admin:dashboard:commerce:settings"]
end
