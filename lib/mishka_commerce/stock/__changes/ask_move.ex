# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Changes.AskMove do
  @moduledoc """
  Asks the store's plugins before a person changes the stock (`commerce:stock:before_move`), before the
  transaction opens. The payload is `%{move: %{variant_ids:, kind:, units:, actor_id:, ...}}`, and a refusal, or a
  plugin that fails, stops the change with its sentence.

  A count of the shelf asks once about all its variants and says so in the context (`asked/2`), since its
  changes share one transaction.

  What an order does is not asked here: the order's own questions come before it, and the units it holds or
  ships are its own.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCommerce.{Events, PluginRun}
  alias MishkaCommerce.Stock.Batch

  @impl true
  def change(%{context: %{stock_asked?: true}} = changeset, _opts, _context), do: changeset

  def change(changeset, _opts, context) do
    Changeset.before_transaction(changeset, fn %{data: %{site_id: site_id}} = changeset ->
      case ask(move(changeset), context.actor, site_id) do
        :ok -> changeset
        {:error, refusal} -> Changeset.add_error(changeset, refusal)
      end
    end)
  end

  @doc "Asks about many variants at once; the changes that follow run with the context this answers."
  @spec asked(map(), keyword()) :: {:ok, map()} | {:error, Exception.t()}
  def asked(move, opts) do
    with :ok <- ask(move, opts[:actor], opts[:tenant]), do: {:ok, %{stock_asked?: true}}
  end

  defp ask(move, actor, site_id) do
    asked = Map.put(move, :actor_id, actor && actor.id)

    case PluginRun.ask(Events.stock_before_move(), %{move: asked}, site_id) do
      {:ok, _payload} ->
        :ok

      {:refuse, sentence} ->
        {:error, InvalidChanges.exception(fields: [:units], message: sentence)}
    end
  end

  defp move(%{data: %Batch{} = batch}) do
    %{lines: lines} = Ash.load!(batch, :lines, tenant: batch.site_id, authorize?: false)

    %{
      kind: :received,
      batch_id: batch.id,
      variant_ids: Enum.map(lines, & &1.variant_id),
      units: Enum.sum_by(lines, & &1.quantity)
    }
  end

  defp move(%{data: %{id: variant_id}, arguments: arguments}) do
    arguments
    |> Map.take([:way, :units, :kind, :note, :from_id, :to_id, :location_id])
    |> Map.put_new(:kind, :moved)
    |> Map.put(:variant_ids, [variant_id])
  end
end
