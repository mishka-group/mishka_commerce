# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.CollectionCount do
  @moduledoc """
  What a card says of the products in a collection, which is counted after the card is there: how many (`:products`), how many
  the site shows (`:shown`), the first four in pictures (`:tiles`), and for the form of a new one how many fit its rules (`:fits`).

      CollectionCount.of(collection, :products)

  Each asks its page to count (`MishkaCommerceWeb.Shared.Counting`), and again when what is in the collection was changed. The
  page says `Counting.attach/1`.
  """

  use Phoenix.LiveComponent

  alias MishkaCommerce.Catalogue.Collections
  alias MishkaCommerceWeb.Parts.Catalogue.{CollectionCards, CollectionForms}
  alias MishkaCommerceWeb.Shared.Counting
  alias MishkaCommerceWeb.Templates.Cards.CollectionCard

  @tiles 4
  @looked_at [:id, :site_id, :kind, :match, :rules, :sort, :hidden, :version]

  @type part :: :products | :shown | :tiles | :fits

  @doc "The live part of a card: what `part` says of `collection`."
  @spec of(map(), part()) :: Phoenix.LiveView.Rendered.t()
  def of(collection, part) do
    assigns = %{
      __changed__: nil,
      id: "commerce-collection-#{part}-#{collection.id || "new"}",
      collection: collection,
      part: part
    }

    ~H"""
    <.live_component module={__MODULE__} id={@id} collection={@collection} part={@part} />
    """
  end

  @impl true
  def update(%{counted: counted}, socket), do: {:ok, assign(socket, :counted, counted)}

  def update(%{id: id, collection: collection, part: part}, socket) do
    looked_at = if connected?(socket), do: Map.take(collection, @looked_at)

    if socket.assigns[:looked_at] != looked_at,
      do: Counting.ask_page(__MODULE__, id, fn -> count(part, collection) end)

    new_socket =
      socket
      |> assign(id: id, part: part, looked_at: looked_at)
      |> assign_new(:counted, fn -> nil end)

    {:ok, new_socket}
  end

  defp count(:products, collection), do: Collections.count(collection)
  defp count(:shown, collection), do: Collections.count(collection, :shown)
  defp count(:fits, collection), do: Collections.fits(collection)

  defp count(:tiles, %{id: id} = collection) do
    [collection]
    |> Collections.first(@tiles)
    |> Map.get(id, [])
    |> Enum.map(&%{photo: &1.listed.photo})
  end

  @impl true
  def render(%{part: :tiles} = assigns) do
    ~H"""
    <div id={@id}><CollectionCard.tiles tiles={@counted || []} /></div>
    """
  end

  def render(assigns) do
    ~H"""
    <span id={@id} aria-busy={is_nil(@counted) && "true"}>{said(@part, @counted)}</span>
    """
  end

  defp said(_part, nil), do: "…"
  defp said(:products, count), do: CollectionCards.products(count)
  defp said(:shown, count), do: CollectionCards.shown(count)
  defp said(:fits, fits), do: CollectionForms.said(fits)
end
