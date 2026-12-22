# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Hooks.RolesSection do
  @moduledoc "Who of the team may do what, on the Settings page (`MishkaCommerceWeb.Parts.Store.Roles`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.settings_sections(),
    key: "store_roles",
    label: gettext_noop("Who can do what"),
    summary: gettext_noop("The ready sets of permissions, and how many people have each."),
    order: 20,
    area: "side",
    component: MishkaCommerceWeb.Parts.Store.Roles,
    permissions: ["admin:dashboard:commerce:settings"]
end
