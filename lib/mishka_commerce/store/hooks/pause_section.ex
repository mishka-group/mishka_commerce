# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Hooks.PauseSection do
  @moduledoc "Pausing the store and opening it, on its Settings page (`MishkaCommerceWeb.Parts.Store.Pause`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.settings_sections(),
    key: "store_pause",
    label: gettext_noop("Pause the store"),
    summary: gettext_noop("Stops the sale for a while, or starts it again."),
    order: 40,
    area: "side",
    component: MishkaCommerceWeb.Parts.Store.Pause,
    permissions: ["admin:dashboard:commerce:settings"]
end
