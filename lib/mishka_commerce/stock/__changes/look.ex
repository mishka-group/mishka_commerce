# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Changes.Look do
  @moduledoc """
  Writes down where the variant stands now. The mark's row is locked first and the numbers are read after, so
  of two jobs that look at once the second sees what the first wrote and has nothing to tell. What was
  crossed is on the record as `:crossed`, and `news/1` is what the plugins are told of it.

  From in stock down is `ran_low`; from sold out up is `came_back`. A product that is not live moves its mark
  and tells nobody.

  Telemetry: `[:mishka_cms, :commerce_stock, :crossed]`, `%{units:}` and `%{site_id:, variant_id:, from:, to:}`.
  """

  use Ash.Resource.Change

  alias Ash.{Changeset, Resource}
  alias MishkaCommerce.Events

  @crossed [:mishka_cms, :commerce_stock, :crossed]

  @impl true
  def change(changeset, _opts, _context) do
    changeset
    |> Changeset.before_action(&now/1)
    |> Changeset.after_action(&crossed/2)
  end

  defp now(%{data: mark} = changeset) do
    mark =
      Ash.get!(mark.__struct__, mark.id,
        tenant: mark.site_id,
        authorize?: false,
        lock: :for_update
      )

    %{now_state: now, unsold: units, variant: %{product: product}} =
      Ash.load!(mark, [:now_state, :unsold, variant: [:product]],
        tenant: mark.site_id,
        authorize?: false
      )

    changeset
    |> Changeset.put_context(:stock, %{from: mark.state, units: units, product: product})
    |> Changeset.force_change_attributes(Map.put(at(mark.state, now), :state, now))
  end

  defp at(:in_stock, now) when now != :in_stock, do: %{ran_low_at: DateTime.utc_now()}
  defp at(:sold_out, now) when now != :sold_out, do: %{came_back_at: DateTime.utc_now()}
  defp at(_from, _now), do: %{}

  defp crossed(%{context: %{stock: %{from: from}}}, %{state: from} = mark), do: {:ok, mark}

  defp crossed(%{context: %{stock: %{from: from} = stock}}, mark) do
    :telemetry.execute(@crossed, %{units: stock.units}, %{
      site_id: mark.site_id,
      variant_id: mark.variant_id,
      from: from,
      to: mark.state
    })

    {:ok, Resource.put_metadata(mark, :crossed, told(from, mark.state, stock.product))}
  end

  defp told(:in_stock, _down, %{status: :live, id: id}), do: {Events.stock_ran_low(), id}
  defp told(:sold_out, _up, %{status: :live, id: id}), do: {Events.stock_came_back(), id}
  defp told(_from, _to, _product), do: nil

  @doc "What a look at a variant tells the plugins (`MishkaCommerce.Resources.Changes.Tell`): the line it crossed, if any."
  @spec news(struct()) :: [{String.t(), map()}]
  def news(mark) do
    case Resource.get_metadata(mark, :crossed) do
      nil ->
        []

      {notice, id} ->
        [{notice, %{variant_id: mark.variant_id, product_id: id, state: mark.state}}]
    end
  end
end
