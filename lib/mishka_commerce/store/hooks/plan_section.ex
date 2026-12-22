# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Hooks.PlanSection do
  @moduledoc "What this install is and costs, on the Settings page (`MishkaCommerceWeb.Parts.Store.Plan`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.settings_sections(),
    key: "store_plan",
    label: gettext_noop("Plan"),
    summary: gettext_noop("What the shop runs on."),
    order: 10,
    area: "side",
    render: {MishkaCommerceWeb.Parts.Store.Plan, :card},
    permissions: ["admin:dashboard:commerce:settings"]

  @impl true
  def shown?(_context), do: not MishkaCommerce.Limits.cloud?()
end
