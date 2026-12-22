# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Check do
  @moduledoc """
  Whether the numbers of a store's stock add up. `drift/1` compares each level with what it is made of:

    * `on_shelf` with the sum of its moves;
    * `held` with the units open holds keep there, and `pre_ordered` with those sold ahead.

  It answers the levels that differ, so an empty list is a store in order. A test asks it after everything
  it does, and the CMS's "check and repair" window asks it for a person
  (`MishkaCommerce.Hooks.Doctor`), who gets it set right by `mend/2`: what is on the shelf is believed and a
  `correction` line is written for the difference; what is held is counted again from the holds.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Stock.{Signals, StockLevel, StockMove}

  @typedoc "A level that does not add up, and what it should say."
  @type drift :: %{
          level: StockLevel.t(),
          moved: integer(),
          held: integer(),
          pre_ordered: integer()
        }

  @doc "The levels of the store whose numbers differ from what they are made of, in one query."
  @spec drift(String.t()) :: [drift()]
  def drift(site_id) do
    StockLevel
    |> Ash.Query.filter(
      on_shelf != moves_total or held != kept_total or pre_ordered != ahead_total
    )
    |> Ash.Query.load([:moves_total, :kept_total, :ahead_total, variant: [:sku]])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(
      &%{level: &1, moved: &1.moves_total, held: &1.kept_total, pre_ordered: &1.ahead_total}
    )
  end

  @doc "Sets the levels right, and answers how many there were."
  @spec mend(String.t(), map() | nil) :: {:ok, non_neg_integer()} | {:error, term()}
  def mend(site_id, actor) do
    Ash.transact([StockLevel, StockMove], fn ->
      StockLevel
      |> Ash.Query.sort(variant_id: :asc, location_id: :asc)
      |> Ash.Query.lock(:for_update)
      |> Ash.read!(tenant: site_id, authorize?: false)

      drifts = drift(site_id)
      Enum.each(drifts, &mended(&1, site_id, actor))
      drifts |> Enum.map(& &1.level.variant_id) |> Enum.uniq() |> Signals.look(site_id)
      length(drifts)
    end)
  end

  defp mended(%{level: level} = drift, site_id, actor) do
    shelf = max(level.on_shelf, drift.held)

    level
    |> Ash.Changeset.for_update(
      :system_shift,
      %{
        on_shelf: shelf - level.on_shelf,
        held: drift.held - level.held,
        pre_ordered: drift.pre_ordered - level.pre_ordered
      },
      tenant: site_id,
      authorize?: false
    )
    |> Ash.update!()

    if shelf != drift.moved do
      group_id = Ash.UUIDv7.generate()

      StockMove
      |> Ash.Changeset.for_create(
        :system_write,
        %{
          variant_id: level.variant_id,
          location_id: level.location_id,
          kind: :correction,
          quantity: shelf - drift.moved,
          before: drift.moved,
          after: shelf,
          note: gettext("Check and repair"),
          actor_id: actor && actor.id,
          source_type: "check",
          source_id: group_id,
          group_id: group_id
        },
        tenant: site_id,
        authorize?: false
      )
      |> Ash.create!()
    end
  end
end
