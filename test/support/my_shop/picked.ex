# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.Picked do
  @moduledoc "The goods are off the shelf, before they are packed."

  use MishkaCommerce.Plugin.FlowStep,
    key: "my_shop.picked",
    label: "Picked",
    summary: "Adds the step Picked between Paid and Packed.",
    after: "paid",
    who: "warehouse",
    target_hours: 4,
    reached_when: "the goods are off the shelf"

  @impl true
  def ready(%{lines: lines}, _site_id) do
    if Enum.all?(lines, & &1.sku),
      do: :ok,
      else: {:refuse, "A line of this order has no SKU, so nobody can pick it."}
  end
end
