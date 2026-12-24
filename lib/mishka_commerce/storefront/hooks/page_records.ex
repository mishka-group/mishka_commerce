# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Hooks.PageRecords do
  @moduledoc """
  Names what a page of the shop can show, on `runtime:page:records`, for a page's "This page shows each". A product moves: an
  old address of one leads to where it is now (`MishkaCommerce.Storefront.Hooks.PageMoved`). A collection keeps the address it
  was made with.
  """

  use Gettext, backend: MishkaCmsCore.Gettext
  use MishkaInstaller.Event.Hook, event: "runtime:page:records", initial: %{priority: 60}

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{Collection, ProductText}

  @samples 8

  @impl true
  def call(%{records: records} = state) when is_list(records),
    do: {:reply, %{state | records: records ++ kinds(state[:site_id])}}

  def call(state), do: {:reply, state}

  defp kinds(site_id) do
    [
      kind("commerce:shop", gettext("Shop"), [], []),
      "commerce:product"
      |> kind(gettext("Product"), ["slug"], products(site_id))
      |> Map.put(:moves, true),
      kind("commerce:collection", gettext("Collection"), ["slug"], collections(site_id)),
      kind("commerce:cart", gettext("The cart of the visitor"), [], []),
      kind("commerce:checkout", gettext("The checkout"), [], []),
      kind("commerce:thanks", gettext("The thanks for an order"), [], [])
    ]
  end

  defp kind(id, label, captures, samples),
    do: %{id: id, group: gettext("Commerce"), label: label, captures: captures, samples: samples}

  defp collections(nil), do: []

  defp collections(site_id) do
    [main | _others] = Languages.site(site_id)

    Collection
    |> Ash.Query.for_read(:public_read, %{}, tenant: site_id)
    |> Ash.Query.limit(@samples)
    |> Ash.read!()
    |> Enum.map(fn %{name: name, slug: slug} ->
      %{label: name, params: %{"slug" => slug, Languages.capture() => main}}
    end)
  end

  defp products(nil), do: []

  defp products(site_id) do
    ProductText
    |> Ash.Query.for_read(:public_read, %{}, tenant: site_id)
    |> Ash.Query.select([:id, :site_id, :name, :slug, :language])
    |> Ash.Query.sort(id: :desc)
    |> Ash.Query.limit(@samples)
    |> Ash.read!()
    |> Enum.map(fn text ->
      %{
        label: "#{text.name} · #{text.language}",
        params: %{"slug" => text.slug, Languages.capture() => text.language}
      }
    end)
  end
end
