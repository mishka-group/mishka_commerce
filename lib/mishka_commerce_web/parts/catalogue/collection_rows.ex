# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.CollectionRows do
  @moduledoc """
  What a line says in the list of the products in a collection (`MishkaCommerce.Catalogue.CollectionRow`) and in the menu of the
  site (`MishkaCommerce.Catalogue.MenuEntry`), and which buttons it has.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerceWeb.Design
  alias MishkaCommerceWeb.Parts.Catalogue.{CollectionCount, ProductRow}

  @doc "The page of the product."
  @spec path(map()) :: String.t()
  def path(%{id: id}), do: "/admin/dashboard/commerce/products/" <> id

  @doc "A product in the collection."
  @spec entry(map(), map()) :: map()
  def entry(%{listed: listed, status: status} = product, _state) do
    {tone, stock} = stock(product)

    %{
      name: ProductRow.name(product),
      note: Bidi.dotted([ProductRow.variants_words(listed.variants), listed.line]),
      look: listed.look,
      price: ProductRow.price_words(product),
      stock: stock,
      stock_tone: tone,
      pill: Design.entry(:product, status),
      off?: status != :live,
      icons?: true
    }
  end

  defp stock(%{status: :draft}), do: {:mute, gettext("not shown, a draft")}
  defp stock(%{status: :archived}), do: {:mute, gettext("not shown, archived")}
  defp stock(%{status: :hidden}), do: {:mute, gettext("not shown, hidden")}
  defp stock(%{listed: %{units: nil}}), do: {:mute, gettext("not counted")}

  defp stock(%{listed: %{units: units, shelves: shelves}}) do
    case Enum.count(shelves, &(&1 == :sold_out)) do
      0 ->
        {if(:low in shelves, do: :warn, else: :ok), ProductRow.to_sell(units)}

      out when out == length(shelves) ->
        {:bad, gettext("sold out")}

      out ->
        {:warn,
         gettext("{$left}, {$count} sold out",
           left: ProductRow.to_sell(units),
           count: Localized.number(out)
         )}
    end
  end

  @doc "Whether a person puts the list in order, so a row moves."
  @spec movable?(map(), map()) :: boolean()
  def movable?(_product, %{filter_values: %{by: "hand"}}), do: true
  def movable?(_product, _state), do: false

  @doc "Whether a person fills the list, so a row can be taken out."
  @spec by_hand?(map(), map()) :: boolean()
  def by_hand?(_product, %{filter_values: %{by: by}}), do: by in ["hand", "sorted"]
  def by_hand?(_product, _state), do: false

  @spec more() :: String.t()
  def more, do: gettext("Show more products")

  @spec empty_text() :: String.t()
  def empty_text,
    do: gettext("What the collection holds is listed here, in the order of the site.")

  @doc "A collection in the menu."
  @spec menu_entry(map(), map()) :: map()
  def menu_entry(%{name: name} = collection, _state),
    do: %{name: name, count: CollectionCount.of(collection, :shown)}

  @spec menu_empty() :: String.t()
  def menu_empty, do: gettext("Turn on \"Show in the menu\" on the page of a collection.")
end
