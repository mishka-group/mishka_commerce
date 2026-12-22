# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Changes.Receive do
  @moduledoc """
  Puts the lines of a batch on the shelf of its place, or with `undo: true` takes them off again. The batch's
  own row moved first, where it still was in the state before, so it runs once whoever presses.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCommerce.Stock.{Ledger, Places, Signals}

  @impl true
  def change(changeset, opts, context) do
    actor_id = context.actor && context.actor.id

    Changeset.after_action(changeset, fn _changeset, %{site_id: site_id} = batch ->
      case moved(batch, actor_id, opts[:undo] == true) do
        {:ok, moves} ->
          Signals.look(Enum.map(moves, & &1.variant_id), site_id)
          {:ok, batch}

        {:error, sentence} ->
          {:error, InvalidChanges.exception(fields: [:state], message: sentence)}
      end
    end)
  end

  defp moved(%{site_id: site_id} = batch, actor_id, false) do
    %{lines: lines} = Ash.load!(batch, :lines, tenant: site_id, authorize?: false)
    place = batch.location_id || Places.main(site_id).id

    entries =
      Enum.map(
        lines,
        &%{
          variant_id: &1.variant_id,
          location_id: place,
          kind: :received,
          quantity: &1.quantity
        }
      )

    facts = %{
      actor_id: actor_id,
      note: batch.name,
      group_id: batch.group_id,
      source_type: "batch",
      source_id: batch.group_id
    }

    case Ledger.write(entries, facts, site_id) do
      {:ok, moves} -> {:ok, moves}
      {:short, _id} -> {:error, gettext("A variant holds 99,999 units at most.")}
    end
  end

  defp moved(%{site_id: site_id} = batch, actor_id, true) do
    facts = %{actor_id: actor_id, note: gettext("Undone"), group_id: Ash.UUIDv7.generate()}

    case Ledger.undo(batch.group_id, facts, site_id) do
      {:ok, moves} -> {:ok, moves}
      {:error, _field, sentence} -> {:error, sentence}
    end
  end
end
