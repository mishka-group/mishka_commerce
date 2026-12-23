# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Hooks.PageFrame do
  @moduledoc """
  What the shop tells the site's layout about its pages, on `runtime:page:frame`: a bar with the shop and where it leads, and on
  the page of a product the languages that product is live in, each at its own address. The layout draws both.
  """

  use MishkaInstaller.Event.Hook, event: "runtime:page:frame", initial: %{priority: 60}

  alias MishkaCommerce.Storefront.{Address, Editions, Source, Words}

  @kinds ["commerce:shop", "commerce:product"]

  @impl true
  def call(%{record: record, source: %Source{} = source} = frame) when record in @kinds do
    {:reply, :halt,
     Map.merge(frame, %{translations: languages(frame, source), section_bar: bar(record, source)})}
  end

  def call(frame), do: {:reply, frame}

  defp bar(record, %{visitor: visitor}) do
    shop = Address.page(visitor, "commerce:shop")

    %{
      title: Words.said("Shop"),
      title_path: shop,
      links: links([{"All products", shop, record == "commerce:shop"}])
    }
  end

  defp links(places) do
    for {label, path, current} <- places,
        is_binary(path),
        do: %{label: Words.said(label), path: path, current: current}
  end

  defp languages(_frame, %{product: %{id: id}, visitor: visitor}), do: Editions.of(id, visitor)
  defp languages(frame, _a_list), do: frame.translations
end
