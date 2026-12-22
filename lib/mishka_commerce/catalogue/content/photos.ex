# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Content.Photos do
  @moduledoc "The `photos` of a product's save. The rules are in `MishkaCommerce.Catalogue.Content`."

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Runtime.Media
  alias MishkaCommerce.Catalogue.Content
  alias MishkaCommerce.Catalogue.Content.Variants

  @doc "What the photos become, nil when none were given."
  @spec rows([map()] | nil, Content.state()) ::
          {:ok, [Content.row()] | nil} | {:error, [Content.refusal()]}
  def rows(nil, _state), do: {:ok, nil}

  def rows(given, %{current: %{photos: held}} = state) do
    rows = given |> Enum.with_index() |> Enum.map(&row(&1, held, state))
    files = Enum.map(rows, &media/1)
    known = files |> Enum.uniq() |> pictures(state.site_id)
    variants = Variants.final_ids(state)

    refusals =
      for {{_row, attrs}, index} <- Enum.with_index(rows),
          {field, message} <-
            [wrong(Enum.at(files, index), Enum.take(files, index), known), shows(attrs, variants)],
          do: {index, field, message, []}

    case refusals do
      [] -> {:ok, rows}
      _some -> {:error, refusals}
    end
  end

  defp row({photo, position}, held, state) do
    attrs =
      photo
      |> Map.take([:media_id, :alt, :variant_id])
      |> shown(photo, state)
      |> Map.put(:position, position)

    {Enum.find(held, &known?(&1, photo)), attrs}
  end

  defp known?(row, %{id: id}) when is_binary(id), do: row.id == id
  defp known?(row, photo), do: row.media_id == photo[:media_id]

  defp shown(attrs, %{variant: values}, state) when is_map(values),
    do: Map.put(attrs, :variant_id, Variants.id_of(values, state))

  defp shown(attrs, _photo, _state), do: attrs

  defp media({row, attrs}), do: Map.get(attrs, :media_id) || (row && row.media_id)

  # A picture of another site is one that is not there.
  defp pictures(ids, site_id) do
    Media
    |> Ash.Query.for_read(:read, %{}, tenant: site_id, authorize?: false)
    |> Ash.Query.filter(id in ^Enum.reject(ids, &is_nil/1) and type == :images)
    |> Ash.Query.select([:id])
    |> Ash.read!(page: false)
    |> MapSet.new(& &1.id)
  end

  defp wrong(file, before, known) do
    cond do
      not MapSet.member?(known, file) ->
        {:media_id, dgettext_noop("errors", "is not a picture of this site's library")}

      file in before ->
        {:media_id, dgettext_noop("errors", "is there twice")}

      true ->
        nil
    end
  end

  defp shows(%{variant_id: id}, variants) when is_binary(id) do
    case id in variants do
      true -> nil
      false -> {:variant_id, dgettext_noop("errors", "is not a variant of this product")}
    end
  end

  defp shows(_attrs, _variants), do: nil
end
