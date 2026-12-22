# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Changes.BatchLines do
  @moduledoc """
  Writes the lines of a new batch: `lines`, each `%{variant_id:, quantity:}`, `units_of`, the units by variant id
  as the form sends them, or the one `variant_id` and `units`. A variant is on one line, and a set on none: its parts come in.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias Ash.Error.Changes.InvalidArgument
  alias MishkaCommerce.Stock.{BatchLine, Places, Shelf}

  require Ash.Query

  @impl true
  def change(changeset, _opts, _context) do
    lines =
      changeset
      |> given()
      |> Enum.map(&%{variant_id: &1[:variant_id], quantity: &1[:quantity]})

    changeset
    |> Changeset.before_action(&checked(&1, lines))
    |> Changeset.after_action(fn _changeset, batch -> {:ok, written(batch, lines)} end)
  end

  defp given(changeset) do
    case Changeset.get_argument(changeset, :lines) do
      [_line | _more] = lines -> Enum.map(lines, &line/1)
      _none -> changeset |> Changeset.get_argument(:units_of) |> by_variant(changeset)
    end
  end

  defp by_variant(%{} = units_of, _changeset) when units_of != %{},
    do: Enum.map(units_of, fn {id, units} -> %{variant_id: id, quantity: units} end)

  defp by_variant(_none, changeset),
    do: [changeset |> Changeset.get_argument(:units) |> the_one(changeset)]

  # From a file or an API the keys are texts.
  defp line(%{"variant_id" => id, "quantity" => units}), do: %{variant_id: id, quantity: units}
  defp line(line), do: line

  defp the_one(units, changeset),
    do: %{variant_id: Changeset.get_argument(changeset, :variant_id), quantity: units}

  defp checked(changeset, lines) do
    ids = Enum.map(lines, & &1.variant_id)
    units = Enum.map(lines, & &1.quantity)

    cond do
      Enum.any?(ids, &is_nil/1) ->
        refuse(changeset, :variant_id, dgettext_noop("errors", "is required"))

      not Enum.all?(units, &(is_integer(&1) and &1 in 1..9_999)) ->
        refuse(changeset, :units, dgettext_noop("errors", "is a whole number from 1 to 9,999"))

      ids != Enum.uniq(ids) ->
        refuse(changeset, :variant_id, dgettext_noop("errors", "is there twice"))

      counted(ids, changeset.tenant) != length(ids) ->
        refuse(
          changeset,
          :variant_id,
          dgettext_noop("errors", "is a set, or is not counted in this store")
        )

      not Places.of_store?(Changeset.get_attribute(changeset, :location_id), changeset.tenant) ->
        refuse(changeset, :location_id, dgettext_noop("errors", "is no place of this store"))

      true ->
        changeset
    end
  end

  defp counted(ids, site_id) do
    Shelf
    |> Ash.Query.filter(id in ^ids and not is_set and product.count_stock)
    |> Ash.count!(tenant: site_id, authorize?: false)
  end

  defp refuse(changeset, field, message),
    do: Changeset.add_error(changeset, InvalidArgument.exception(field: field, message: message))

  defp written(%{site_id: site_id} = batch, lines) do
    %{records: written} =
      lines
      |> Enum.with_index(&Map.merge(&1, %{batch_id: batch.id, position: &2}))
      |> Ash.bulk_create!(BatchLine, :system_write,
        tenant: site_id,
        authorize?: false,
        return_records?: true
      )

    %{batch | lines: Enum.sort_by(written, & &1.position)}
  end
end
