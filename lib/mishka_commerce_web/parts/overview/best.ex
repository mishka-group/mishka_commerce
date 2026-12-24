# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Best do
  @moduledoc ~S("Best sellers": the products with the most units in the orders of the last 30 days.)

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.{Amount, Numbers}
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Overview.Frame
  alias MishkaCommerceWeb.Parts.Stock.Words

  @doc false
  @spec load(map(), map(), map()) :: [map()] | :failed
  def load(user, _config, _context), do: Frame.read(Numbers, :products, [user, "month"])

  @doc "Draws a bar for each product."
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    assigns = assign(assigns, :rows, rows(assigns.data))

    ~H"""
    <Frame.card
      widget={@widget}
      data={@data}
      icon="star"
      tone={:warn}
      sub={Frame.month()}
      empty={if(@rows == [], do: gettext("Nothing was sold in these days."))}
      more={gettext("Products")}
      to="/admin/dashboard/commerce/products"
    >
      <Components.bars rows={@rows} />
    </Frame.card>
    """
  end

  defp rows(products) when is_list(products) do
    for product <- products do
      %{
        label: product.name,
        value: product.units,
        shown: Words.units(product.units),
        note: Amount.words(product.sales),
        navigate: "/admin/dashboard/commerce/products/#{product.id}"
      }
    end
  end

  defp rows(_failed), do: []
end
