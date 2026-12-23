# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.VariantRow do
  @moduledoc """
  The words of a variant in a list, out of `MishkaCommerce.Catalogue.Calculations.VariantListed`, and which of the two looks
  of its table is drawn (`MishkaCommerce.Catalogue.Fragments.VariantAdmin`).
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Catalogue.Fragments.ProductFilters
  alias MishkaCommerce.Catalogue.Look
  alias MishkaCommerceWeb.Design
  alias MishkaCommerceWeb.Parts.Catalogue.ProductRow
  alias MishkaCommerceWeb.Shared.Money
  alias MishkaGervaz.Table.Templates.Shared
  alias Phoenix.LiveView.JS

  @doc "Whether the cells are typed over."
  @spec grid?(map()) :: boolean()
  def grid?(%{template: template}), do: template.name() == :commerce_edit_grid

  @doc "Whether the rows are read, not typed over."
  @spec list?(map()) :: boolean()
  def list?(state), do: not grid?(state)

  @doc "Whether it is the grid of the page Products."
  @spec grid_of_all?(map()) :: boolean()
  def grid_of_all?(state), do: grid?(state) and ProductFilters.every_product?(state)

  @doc "Whether the table stands on the page by itself, as on the page Products, and not in the card of one product."
  @spec alone?(map()) :: boolean()
  def alone?(state), do: ProductFilters.every_product?(state)

  @doc "Whether the rows are of more than one store."
  @spec stores?(map()) :: boolean()
  def stores?(state), do: grid_of_all?(state) and Shared.across_tenants?(state)

  @doc "The place whose parts join the columns: the grid of the page Products has one."
  @spec columns_place(map()) :: String.t() | nil
  def columns_place(state), do: if(grid_of_all?(state), do: "commerce:products:grid_columns")

  @doc "The place whose parts join the filters, on the page Products."
  @spec filters_place(map()) :: String.t() | nil
  def filters_place(state), do: if(grid_of_all?(state), do: "commerce:products:filters")

  @doc "What the grid's close button runs on the page Products, which draws its list of products again."
  @spec close(map()) :: JS.t() | nil
  def close(state), do: if(ProductFilters.every_product?(state), do: JS.push("products_grid"))

  @doc "What its product is called."
  @spec product(map()) :: String.t()
  def product(%{listed: %{product: name}}) when is_binary(name) and name != "", do: name
  def product(_unnamed), do: gettext("No name yet")

  @doc "Its photo, or its tile."
  @spec look(map()) :: Look.t()
  def look(%{listed: %{look: look}}), do: look

  @doc """
  What tells it from the others of its product: its own picture or colour. The product's main photo would be the same in
  every row, and stands beside them.
  """
  @spec tile(map()) :: Look.t()
  def tile(%{listed: %{look: %{from: "photo"} = look}}), do: %{look | photo: nil}
  def tile(%{listed: %{look: look}}), do: look

  @doc "What it is called beside the others of its product."
  @spec label(map()) :: String.t()
  def label(%{listed: %{label: label}}) when is_binary(label), do: label
  def label(_only), do: gettext("One size")

  @doc "Its SKU, and that it is not for sale."
  @spec sub(map()) :: String.t()
  def sub(%{sku: sku, active: true}), do: sku
  def sub(%{sku: sku}), do: gettext("{$sku}, not for sale", sku: sku)

  @doc "The buyers who asked to be told."
  @spec mark(map()) :: String.t() | nil
  def mark(variant), do: ProductRow.mark(variant)

  @doc "The price before, in words."
  @spec before(map()) :: String.t() | nil
  def before(%{listed: %{before: before}}), do: Money.words(before)

  @doc "Its stock as the column draws it (`MishkaCommerceWeb.Templates.Columns.Stock`)."
  @spec stock(map()) :: map()
  def stock(%{listed: %{counted?: false}}),
    do: %{title: "∞", states: [], note: gettext("not counted"), tone: :mute}

  def stock(%{listed: %{to_sell: units, state: state}}) do
    entry = Design.entry(:stock, state)

    %{
      title: Localized.number(units || 0),
      states: [],
      pill: entry,
      note: entry.label,
      tone: entry.tone
    }
  end

  @doc "The number on the shelf, or why there is none."
  @spec on_shelf(map()) :: String.t()
  def on_shelf(%{listed: %{counted?: false}}), do: gettext("not counted")
  def on_shelf(%{listed: %{set?: true}}), do: gettext("from its parts")
  def on_shelf(%{listed: %{on_shelf: units}}), do: Localized.number(units)

  @doc "The status, on the first variant of a product."
  @spec status(map()) :: String.t()
  def status(%{position: 0, listed: %{status: status}}), do: Design.entry(:product, status).label
  def status(_another), do: ""

  @doc "The units open orders and checkouts hold."
  @spec held(map()) :: String.t()
  def held(%{listed: %{held: units}}), do: Localized.number(units)

  @doc "The units on their way."
  @spec coming(map()) :: String.t()
  def coming(%{listed: %{coming: 0}}), do: "–"
  def coming(%{listed: %{coming: units}}), do: "+" <> Localized.number(units)

  @doc "The units that left in 30 days."
  @spec sold(map()) :: String.t()
  def sold(%{listed: %{sold: units}}), do: Localized.number(units)
end
