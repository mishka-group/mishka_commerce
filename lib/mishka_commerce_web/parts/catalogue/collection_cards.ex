# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.CollectionCards do
  @moduledoc """
  The words of a collection, out of `MishkaCommerce.Catalogue.Calculations.CollectionListed`: its card in the gallery, its
  pills, and what the page One collection says of it.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.{Languages, Seo}
  alias MishkaCommerce.Catalogue.Collections
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerce.Storefront.Address
  alias MishkaCommerceWeb.Design
  alias MishkaCommerceWeb.Parts.Catalogue.CollectionCount
  alias MishkaCommerceWeb.Shared.StoreName
  alias MishkaGervaz.Table.Templates.Shared

  @collections "/admin/dashboard/commerce/collections"

  @doc "The page of all collections."
  @spec path() :: String.t()
  def path, do: @collections

  @doc "The page of one."
  @spec path(map() | String.t()) :: String.t()
  def path(%{id: id}), do: path(id)
  def path(id) when is_binary(id), do: @collections <> "/" <> id

  ## The card

  @doc "What the gallery's card draws (`MishkaCommerceWeb.Templates.Cards.CollectionCard`)."
  @spec card(map(), map()) :: map()
  def card(%{listed: listed} = collection, state) do
    %{
      name: collection.name,
      other_name: listed.other,
      pill: kind_pill(collection),
      count: CollectionCount.of(collection, :products),
      note: line(collection),
      tiles: CollectionCount.of(collection, :tiles),
      chips: chips(collection),
      store: if(Shared.across_tenants?(state), do: StoreName.of(collection.site_id)),
      dim?: collection.hidden
    }
  end

  @doc "Kept by hand, or automatic."
  @spec kind_pill(map()) :: map()
  def kind_pill(%{kind: :hand}), do: Design.pill(:mute, gettext("Kept by hand"))
  def kind_pill(%{kind: :rule}), do: Design.pill(:blue, gettext("Automatic"))

  @doc "How many of its products the site shows."
  @spec shown(Collections.count()) :: String.t()
  def shown({:at_least, _count} = more),
    do: gettext("{$count} products shown on the site", count: number(more))

  def shown({:exact, count}) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} product shown on the site}}
      *   {{{$count} products shown on the site}}\
      """,
      count: count
    )
  end

  @doc "On the site, or hidden from it."
  @spec site_pill(map()) :: map()
  def site_pill(%{hidden: true}), do: Design.pill(:warn, gettext("Hidden"))
  def site_pill(_shown), do: Design.pill(:ok, gettext("On the site"))

  @doc "Where a visitor finds it, whole, nil while it is hidden or the page of collections is not shown."
  @spec shown_at(map()) :: String.t() | nil
  def shown_at(%{hidden: false, site_id: site_id} = collection) do
    with address when is_binary(address) <- address(collection),
         do: Seo.absolute(address, Address.base(site_id))
  end

  def shown_at(_hidden), do: nil

  @doc "Its address on the site, in the main language, hidden or not; nil while the shop has no page of a collection."
  @spec address(map()) :: String.t() | nil
  def address(%{slug: slug, site_id: site_id}) do
    [main | _others] = Languages.site(site_id)
    Address.plain(site_id, "commerce:collection", main, %{"slug" => slug})
  end

  defp line(%{kind: :rule} = collection), do: rules(collection)
  defp line(%{note: note}) when is_binary(note) and note != "", do: note
  defp line(_by_hand), do: gettext("Picked by hand")

  @doc "The rules in one sentence."
  @spec rules(map()) :: String.t()
  def rules(%{match: :any, listed: %{words: words}}),
    do: words |> Bidi.isolated() |> Enum.join(" #{gettext("or")} ")

  def rules(%{listed: %{words: words}}),
    do: words |> Bidi.isolated() |> Enum.join(" #{gettext("and")} ")

  @doc "A count as it is written: 18, or 1,000+ when there are more than were counted."
  @spec number(Collections.count()) :: String.t()
  def number({:exact, count}), do: Localized.number(count)
  def number({:at_least, count}), do: gettext("{$count}+", count: Localized.number(count))

  @doc "A number of products in words."
  @spec products(Collections.count()) :: String.t()
  def products({:at_least, _count} = more), do: gettext("{$count} products", count: number(more))

  def products({:exact, count}) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} product}}
      *   {{{$count} products}}\
      """,
      count: count
    )
  end

  defp chips(%{listed: listed} = collection) do
    where(collection) ++
      waiting(collection) ++
      unnamed(listed.unnamed) ++ Enum.map(listed.plugins, &plugin/1)
  end

  defp where(%{hidden: true}), do: [%{text: gettext("Hidden"), tone: :mute}]

  defp where(%{in_menu: false, on_home: false}), do: [gettext("By its address only")]

  defp where(%{in_menu: in_menu, on_home: on_home}) do
    for {true, words} <- [
          {in_menu, gettext("In the menu")},
          {on_home, gettext("On the home page")}
        ],
        do: words
  end

  defp waiting(%{kind: :rule}), do: []

  defp waiting(%{drafts_count: drafts, archived_count: archived}) do
    for {count, words} <- [{drafts, &drafts/1}, {archived, &archived/1}],
        count > 0,
        do: %{text: words.(count), tone: :warn}
  end

  defp drafts(count) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} draft}}
      *   {{{$count} drafts}}\
      """,
      count: count
    )
  end

  defp archived(count), do: gettext("{$count} archived", count: Localized.number(count))

  defp unnamed(nil), do: []

  defp unnamed(language) do
    words = gettext("No {$language} name", language: Languages.name(language))
    [%{text: words, tone: :warn}]
  end

  defp plugin({:on, label}), do: %{text: label, plugin: true}
  defp plugin({:off, label}), do: %{text: off(label), tone: :bad}

  @doc "What a rule of a plugin that is off, or gone, comes to."
  @spec off(String.t() | nil) :: String.t()
  def off(nil), do: gettext("Its plugin is gone: nothing fits")
  def off(label), do: gettext("{$plugin} is off: nothing fits", plugin: label)

  ## Its filters

  @doc "The tabs of the list."
  @spec tabs() :: [{String.t(), String.t()}]
  def tabs do
    [
      {gettext("Kept by hand"), "hand"},
      {gettext("Automatic"), "rule"},
      {gettext("Hidden"), "hidden"}
    ]
  end

  @doc "The collections of a tab."
  @spec of_tab(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def of_tab(query, "hand", _state), do: Ash.Query.filter(query, kind == :hand)
  def of_tab(query, "rule", _state), do: Ash.Query.filter(query, kind == :rule)
  def of_tab(query, "hidden", _state), do: Ash.Query.filter(query, hidden)
  def of_tab(query, _every, _state), do: query

  @doc "What stands while no collection is there."
  @spec empty_text() :: String.t()
  def empty_text do
    gettext(
      "A collection is a page of the site that lists some of the products: pick them yourself, or let a rule do it."
    )
  end

  @spec more() :: String.t()
  def more, do: gettext("Show more")
end
