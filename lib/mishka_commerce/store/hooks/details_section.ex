# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Hooks.DetailsSection do
  @moduledoc "The first card of Commerce's Settings page: the store's details (`MishkaCommerceWeb.Parts.Store.Details`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.settings_sections(),
    key: "store_details",
    label: gettext_noop("Store details"),
    summary:
      gettext_noop("What is printed on invoices, and what amounts and dates are counted in."),
    order: 10,
    area: "main",
    component: MishkaCommerceWeb.Parts.Store.Details,
    permissions: ["admin:dashboard:commerce:settings"]
end
