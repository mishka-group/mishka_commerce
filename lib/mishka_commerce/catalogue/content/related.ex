# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Content.Related do
  @moduledoc "The `related` of a product's save. The rules are in `MishkaCommerce.Catalogue.Content`."

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Catalogue.{Content, Product}

  @doc "What the products chosen by hand become, nil when none were given. The counted ones are kept."
  @spec rows([map()] | nil, Content.state()) ::
          {:ok, [Content.row()] | nil} | {:error, [Content.refusal()]}
  def rows(nil, _state), do: {:ok, nil}

  def rows(given, %{id: id, site_id: site_id, current: %{related: held}}) do
    ids = Enum.map(given, & &1.related_product_id)
    found = read(ids, site_id)

    refusals =
      for {related, index} <- Enum.with_index(ids),
          message = wrong(related, id, related in Enum.take(ids, index), found),
          do: {index, :related_product_id, message, []}

    {counted, by_hand} = Enum.split_with(held, &(&1.source == :bought_together))

    case refusals do
      [] -> {:ok, chosen(ids, by_hand) ++ Enum.map(counted, &{&1, %{}})}
      _some -> {:error, refusals}
    end
  end

  defp chosen(ids, by_hand) do
    ids
    |> Enum.with_index()
    |> Enum.map(fn {id, position} ->
      case Enum.find(by_hand, &(&1.related_product_id == id)) do
        nil -> {nil, %{related_product_id: id, position: position}}
        row -> {row, %{position: position}}
      end
    end)
  end

  defp read(ids, site_id) do
    Product
    |> Ash.Query.filter(id in ^ids and status != :archived)
    |> Ash.Query.select([:id])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> MapSet.new(& &1.id)
  end

  defp wrong(id, id, _twice?, _found), do: dgettext_noop("errors", "is the product itself")
  defp wrong(_related, _id, true, _found), do: dgettext_noop("errors", "is there twice")

  defp wrong(related, _id, _twice?, found) do
    case MapSet.member?(found, related) do
      true -> nil
      false -> dgettext_noop("errors", "is not a product of this store")
    end
  end
end
