# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Calculations.TypeUse do
  @moduledoc """
  How a record type is used: `%{records: 3, picked: 48, of: 90}`, the records it has, and how many of all the products, variants and
  collections it is picked on have one.
  """

  use Ash.Resource.Calculation

  require Ash.Query

  alias MishkaCommerce.Custom.{Carriers, Field, Fields, TypeRecord}

  @impl true
  def load(_query, _opts, _context), do: [:picked_on, :site_id]

  @impl true
  def calculate(types, _opts, _context) do
    stores = types |> Enum.map(& &1.site_id) |> Enum.uniq() |> Map.new(&{&1, store(&1)})

    Enum.map(types, fn %{id: id, site_id: site_id, picked_on: records} ->
      %{records: held, filled: filled, counts: counts} = stores[site_id]

      %{
        records: held[id] || 0,
        picked: Enum.sum_by(records, &Map.get(filled, {id, &1}, 0)),
        of: Enum.sum_by(records, &counts[&1])
      }
    end)
  end

  defp store(site_id) do
    scope = [tenant: site_id, authorize?: false]
    filled = Fields.filled(site_id)

    held =
      TypeRecord
      |> Ash.Query.filter(is_nil(archived_at))
      |> Ash.Query.select([:type_id])
      |> Ash.read!(scope)
      |> Enum.frequencies_by(& &1.type_id)

    fields =
      Field
      |> Ash.Query.filter(not is_nil(type_id))
      |> Ash.Query.select([:type_id, :record])
      |> Ash.read!(scope)
      |> Map.new(&{{&1.type_id, &1.record}, filled[&1.id] || 0})

    %{records: held, filled: fields, counts: Carriers.counts(site_id)}
  end
end
