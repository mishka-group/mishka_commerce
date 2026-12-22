# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Content.Parts do
  @moduledoc "The `parts` of a set's save. The rules are in `MishkaCommerce.Catalogue.Content`."

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Catalogue.{Bundle, Content, Variant}
  alias MishkaCommerce.Catalogue.Content.{Options, Variants}

  @doc "What the parts become, nil when none were given."
  @spec rows([map()] | nil, Content.state()) ::
          {:ok, [Content.row()] | nil} | {:error, [Content.refusal()]}
  def rows(nil, %{current: %{parts: []}}), do: {:ok, nil}

  def rows(nil, state) do
    with :ok <- one_variant(state), do: {:ok, nil}
  end

  def rows([], _state), do: {:ok, []}

  def rows(given, %{current: %{parts: held}} = state) do
    with :ok <- one_variant(state),
         :ok <- no_part(state),
         :ok <- fits(given, state) do
      rows = given |> Enum.with_index() |> Enum.map(&row(&1, held))
      {:ok, rows}
    end
  end

  defp row({%{part_variant_id: id, quantity: quantity}, position}, held) do
    attrs = %{quantity: quantity, position: position}

    case Enum.find(held, &(&1.part_variant_id == id)) do
      nil -> {nil, Map.put(attrs, :part_variant_id, id)}
      row -> {row, attrs}
    end
  end

  defp one_variant(state) do
    case {Options.final(state), Variants.final_ids(state)} do
      {[], [_only]} -> :ok
      _more -> refuse(dgettext_noop("errors", "need a product with one variant and no options"))
    end
  end

  defp no_part(%{id: id, site_id: site_id}) do
    Bundle
    |> Ash.Query.filter(part_variant.product_id == ^id)
    |> Ash.exists?(tenant: site_id, authorize?: false)
    |> case do
      true -> refuse(dgettext_noop("errors", "can't be in a product that is a part of a set"))
      false -> :ok
    end
  end

  defp refuse(message), do: {:error, [{nil, :parts, message, []}]}

  defp fits(given, %{id: id, site_id: site_id}) do
    ids = Enum.map(given, & &1.part_variant_id)
    found = ids |> read(site_id) |> Map.new(&{&1.id, &1.product})

    refusals =
      for {part, index} <- Enum.with_index(ids),
          message = wrong(found[part], part in Enum.take(ids, index), id),
          do: {index, :part_variant_id, message, []}

    case refusals do
      [] -> :ok
      _some -> {:error, refusals}
    end
  end

  defp read(ids, site_id) do
    Variant
    |> Ash.Query.filter(id in ^ids)
    |> Ash.Query.select([:id, :product_id])
    |> Ash.Query.load(product: [:is_set])
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  defp wrong(_product, true, _id), do: dgettext_noop("errors", "is there twice")
  defp wrong(nil, _twice?, _id), do: dgettext_noop("errors", "is not a variant of this store")
  defp wrong(%{id: id}, _twice?, id), do: dgettext_noop("errors", "is the set itself")
  defp wrong(%{is_set: true}, _twice?, _id), do: dgettext_noop("errors", "is a set itself")
  defp wrong(%{status: :archived}, _twice?, _id), do: dgettext_noop("errors", "is archived")

  defp wrong(%{count_stock: false}, _twice?, _id),
    do: dgettext_noop("errors", "does not count its stock")

  defp wrong(_product, _twice?, _id), do: nil
end
