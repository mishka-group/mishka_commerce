# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.PlainFeed do
  @moduledoc """
  The feed Commerce has by itself: every product with a photo and a price, as RSS with the names of its fields most shopping
  sites read (`g:price`, `g:availability`), one item a variant. It asks for no barcode.
  """

  use MishkaCommerce.Plugin.Feed,
    key: "plain",
    label: "Plain feed link",
    summary: "A link any site can read your products from.",
    extension: "xml",
    content_type: "application/rss+xml"

  @there %{in_stock: "in_stock", pre_order: "preorder", sold_out: "out_of_stock"}

  @impl true
  def open(store) do
    [
      ~s(<?xml version="1.0" encoding="UTF-8"?>\n),
      ~s(<rss version="2.0" xmlns:g="http://base.google.com/ns/1.0">\n<channel>\n),
      tag("title", store.name),
      tag("link", store.url),
      tag("description", store.name),
      tag("language", store.language)
    ]
  end

  @impl true
  def close(_store), do: "</channel>\n</rss>\n"

  @impl true
  def entry(%{picture: nil}), do: {:skip, :no_photo}
  def entry(%{price: nil}), do: {:skip, :no_price}

  def entry(thing) do
    {:ok,
     [
       "<item>\n",
       tag("g:id", thing.id),
       tag("g:item_group_id", thing.group),
       tag("title", title(thing)),
       tag("description", thing.text),
       tag("link", thing.link),
       tag("g:image_link", thing.picture),
       tag("g:price", "#{thing.price} #{thing.currency}"),
       tag("g:sale_price", thing.sale_price && "#{thing.sale_price} #{thing.currency}"),
       tag("g:availability", @there[thing.there]),
       tag("g:gtin", thing.barcode),
       tag("g:mpn", thing.sku),
       tag("g:condition", "new"),
       "</item>\n"
     ]}
  end

  defp title(%{title: title, options: options}) when options == %{}, do: title

  defp title(%{title: title, options: options}),
    do: title <> ", " <> (options |> Enum.sort() |> Enum.map_join(", ", &elem(&1, 1)))

  defp tag(_name, nil), do: []
  defp tag(name, text), do: ["<", name, ">", safe(text), "</", name, ">\n"]

  # What XML 1.0 has no place for is left out, and the rest written as text.
  defp safe(text) do
    text
    |> String.replace(
      ~r/[^\x{9}\x{A}\x{D}\x{20}-\x{D7FF}\x{E000}-\x{FFFD}\x{10000}-\x{10FFFF}]/u,
      ""
    )
    |> Phoenix.HTML.html_escape()
    |> Phoenix.HTML.safe_to_string()
  end
end
