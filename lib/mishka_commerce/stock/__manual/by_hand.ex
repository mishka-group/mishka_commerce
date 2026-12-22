# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Manual.ByHand do
  @moduledoc """
  What a person does to the stock of one variant: `does: :change`, `:move` or `:low_from`, on
  `MishkaCommerce.Stock.Shelf`, and `:undo` on a `MishkaCommerce.Stock.StockMove`. The row that is updated is the
  one the policies let the person at; the numbers move through `MishkaCommerce.Stock.Ledger`. The record that
  comes back has `:group_id` in its metadata, which an undo names.
  """

  use Ash.Resource.ManualUpdate
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Error.Changes.InvalidArgument
  alias Ash.Resource
  alias MishkaCommerce.Stock.{Ledger, Shelf, Signals}

  @impl true
  def update(%{data: record, arguments: arguments} = changeset, opts, %{actor: actor}) do
    group_id = arguments[:group_id] || Ash.UUIDv7.generate()
    facts = %{actor_id: actor && actor.id, group_id: group_id, note: arguments[:note]}

    case run(opts[:does], record, changeset, facts) do
      {:ok, moves} ->
        Signals.look(moves |> Enum.map(& &1.variant_id) |> Enum.uniq(), record.site_id)
        {:ok, Resource.put_metadata(fresh(record), :group_id, group_id)}

      {:error, field, sentence} ->
        {:error, InvalidArgument.exception(field: field, message: sentence)}
    end
  end

  defp run(does, %Shelf{} = shelf, %{arguments: arguments}, facts)
       when does in [:change, :move] do
    case Ash.load!(shelf, [:is_set, product: [:id]], tenant: shelf.site_id, authorize?: false) do
      %{is_set: true} ->
        {:error, :units, gettext("A set has no stock of its own. Change the stock of its parts.")}

      %{product: %{count_stock: false}} ->
        {:error, :units, gettext("The stock of this product is not counted.")}

      _counted when does == :change ->
        Ledger.change(shelf.id, arguments, facts, shelf.site_id)

      _counted ->
        Ledger.move(shelf.id, arguments, facts, shelf.site_id)
    end
  end

  defp run(:undo, %{source_type: nil} = move, _changeset, facts) do
    Ledger.undo(move.group_id, %{facts | note: gettext("Undone")}, move.site_id)
  end

  defp run(:undo, _of_a_batch_or_an_order, _changeset, _facts),
    do: {:error, :base, gettext("This is undone where it was made.")}

  defp fresh(%resource{} = record),
    do: Ash.get!(resource, record.id, tenant: record.site_id, authorize?: false)
end
