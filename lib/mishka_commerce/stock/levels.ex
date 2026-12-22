# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Levels do
  @moduledoc """
  The one door to the numbers of a place. `shift/5` moves them by one atomic update that also says there is
  enough, so two buyers who come at the same instant are settled by the database: the second waits for the
  first to commit, looks again, and finds what is left (ADR 0006).

  Everybody who moves more than one level does it in the order of `variant_id`, then `location_id`, so no two
  ever wait for each other.
  """

  require Ash.Query

  alias MishkaCommerce.Stock.{StockLevel, StockMark}

  @most 99_999

  @typedoc "What a level moves by."
  @type by :: %{
          optional(:on_shelf) => integer(),
          optional(:held) => integer(),
          optional(:pre_ordered) => integer()
        }

  @doc "The most units of one variant."
  @spec most() :: pos_integer()
  def most, do: @most

  @doc "The levels of the variants, by the variant, in the order they are locked in. Two or more locked with `lock?`."
  @spec read([String.t()], String.t(), boolean()) :: %{String.t() => [StockLevel.t()]}
  def read(variant_ids, site_id, lock? \\ false) do
    StockLevel
    |> Ash.Query.filter(variant_id in ^variant_ids)
    |> Ash.Query.sort(variant_id: :asc, location_id: :asc)
    |> locked(lock?)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.group_by(& &1.variant_id)
  end

  @doc "The level as it is now, with its row, and no other of the variant, locked until the transaction ends."
  @spec lock(StockLevel.t(), String.t()) :: StockLevel.t()
  def lock(%StockLevel{id: id}, site_id) do
    StockLevel
    |> Ash.Query.filter(id == ^id)
    |> Ash.Query.lock(:for_update)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
  end

  defp locked(query, true), do: Ash.Query.lock(query, :for_update)
  defp locked(query, false), do: query

  @doc "What can be sold of a variant with these levels, below nothing when more was sold ahead than came."
  @spec free([StockLevel.t()]) :: integer()
  def free(levels), do: Enum.sum_by(levels, &(&1.on_shelf - &1.held - &1.pre_ordered))

  @doc """
  Moves the level of a variant at a place, or answers `:short` and moves nothing: there would be more held
  than there is, less than nothing, more than #{@most}, or, with `cap`, more sold ahead than the store said.
  """
  @spec shift(String.t(), String.t(), String.t(), by(), pos_integer() | nil) ::
          {:ok, StockLevel.t()} | :short
  def shift(site_id, variant_id, location_id, by, cap \\ nil) do
    by = Map.merge(%{on_shelf: 0, held: 0, pre_ordered: 0}, by)

    StockLevel
    |> Ash.Query.filter(variant_id == ^variant_id and location_id == ^location_id)
    |> enough(by, cap)
    |> Ash.bulk_update!(:system_shift, by,
      strategy: :atomic,
      return_records?: true,
      notify?: true,
      tenant: site_id,
      authorize?: false
    )
    |> case do
      %{records: [level]} -> {:ok, level}
      %{records: []} -> :short
    end
  end

  defp enough(query, by, cap) do
    query
    |> Ash.Query.filter(
      held + ^by.held >= 0 and on_shelf + ^by.on_shelf >= held + ^by.held and
        on_shelf + ^by.on_shelf <= ^@most and pre_ordered + ^by.pre_ordered >= 0
    )
    |> capped(by, cap)
  end

  defp capped(query, _by, nil), do: query

  defp capped(query, by, cap),
    do: Ash.Query.filter(query, pre_ordered + ^by.pre_ordered <= ^cap)

  @doc "Makes sure the variant has a level at the place, and a mark (`MishkaCommerce.Stock.StockMark`)."
  @spec open(String.t(), String.t(), String.t()) :: :ok
  def open(site_id, variant_id, location_id) do
    opts = [tenant: site_id, authorize?: false]
    given = %{variant_id: variant_id, location_id: location_id}

    StockLevel |> Ash.Changeset.for_create(:system_open, given, opts) |> Ash.create!()

    StockMark
    |> Ash.Changeset.for_create(:system_open, %{variant_id: variant_id}, opts)
    |> Ash.create!()

    :ok
  end
end
