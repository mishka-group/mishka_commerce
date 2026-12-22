# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Hooks.ChangesSection do
  @moduledoc "The last changes of the store, on its Settings page (`MishkaCommerceWeb.Parts.Store.Changes`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.settings_sections(),
    key: "store_changes",
    label: gettext_noop("Last changes"),
    summary: gettext_noop("Who changed what in the store."),
    order: 30,
    area: "side",
    component: MishkaCommerceWeb.Parts.Store.Changes,
    permissions: ["admin:dashboard:commerce:settings"]
end
