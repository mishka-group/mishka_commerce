# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Hooks.CollectionTexts do
  @moduledoc """
  The collections on the page Languages and currencies (`MishkaCommerce.Plugin.Texts`): how many have their words in each
  language, and which have not. A collection is written in a language when it has a name there, and the line under it
  when it has one in the main language. A deleted one is not counted.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.Texts,
    key: "collections",
    label: gettext_noop("Collections"),
    summary: gettext_noop("The names of the collections, and the line under each."),
    order: 20

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.Collection
  alias MishkaCommerce.Catalogue.Helpers.CollectionWords

  @impl true
  def counts(site_id, languages) do
    main = Languages.primary(site_id)
    collections = collections(site_id)

    Map.new(languages, fn language ->
      done = Enum.count(collections, &(lacks(&1, language, main) == nil))
      {language, {done, length(collections)}}
    end)
  end

  defp collections(site_id) do
    Collection
    |> Ash.Query.for_read(:list, %{}, tenant: site_id, authorize?: false)
    |> Ash.Query.select([:id, :name, :note, :texts])
    |> Ash.Query.sort(inserted_at: :desc)
    |> Ash.read!()
  end

  @impl true
  def missing(site_id, language, limit) do
    main = Languages.primary(site_id)

    site_id
    |> collections()
    |> Stream.flat_map(&gap(&1, language, main))
    |> Enum.take(limit)
  end

  defp gap(%{id: id, name: name} = collection, language, main) do
    case lacks(collection, language, main) do
      nil ->
        []

      {what, state} ->
        path = "/admin/dashboard/commerce/collections/#{id}"
        [%{id: id, name: name, what: what, state: state, path: path}]
    end
  end

  defp lacks(_collection, main, main), do: nil

  defp lacks(%{note: note} = collection, language, _main) do
    text = CollectionWords.text(collection, language)

    case {CollectionWords.word(text, :name), CollectionWords.word(text, :note), note} do
      {nil, _under, none} when none in [nil, ""] ->
        {gettext("Name"), :not_started}

      {nil, _under, _note} ->
        {gettext("Name and the line under it"), :not_started}

      {_name, nil, note} when note not in [nil, ""] ->
        {gettext("The line under the name"), :partly}

      _written ->
        nil
    end
  end
end
