# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.Heavy do
  @moduledoc "How heavy an order is, for the \"if\" of a rule."

  use MishkaCommerce.Plugin.RulePart,
    part: :condition,
    key: "my_shop.heavy",
    label: "Weight of the order",
    summary: "What all of its products weigh together.",
    icon: "box"

  import Ash.Expr

  @impl true
  def asks(_site_id),
    do: %{kind: :number, min: 0, max: 1000, unit: "kg", ops: [{"is over", "over"}]}

  @impl true
  def holds("over", kilos, _site_id),
    do: expr(sum(lines, field: :weight_grams) > ^(kilos * 1000))
end
