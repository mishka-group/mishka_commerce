# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.CareCard do
  @moduledoc "How to look after a product, beside it."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.product_side(),
    key: "my_shop.care_card",
    label: "Care",
    summary: "How to look after the product.",
    render: {__MODULE__, :card},
    permissions: ["admin:dashboard:commerce:catalogue"]

  alias MishkaCommerceWeb.Components

  @doc "The card, given `part`, `record` (the product) and `context`."
  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <Components.card title={gettext("Care")} testid="my-shop-care">
      {gettext("Wash by hand.")}
    </Components.card>
    """
  end
end
