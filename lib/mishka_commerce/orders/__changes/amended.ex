# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.Amended do
  @moduledoc """
  Writes a changed order (`MishkaCommerce.Orders.Changing`): its amounts, its lines, what it keeps on the shelf and the line of its
  history, all in one transaction, once it is locked. One that somebody changed or packed meanwhile is refused.
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Orders.Changes.{Bought, Happened, Now}
  alias MishkaCommerce.Orders.{Changing, OrderLine, Taking}
  alias MishkaCommerce.Stock

  @impl true
  def change(changeset, _opts, %{actor: actor}) do
    changeset
    |> Changeset.before_action(&(&1 |> Now.locked() |> judged()))
    |> Changeset.after_action(&written(&1, &2, actor))
  end

  defp judged(%{data: order} = changeset) do
    seen = Changeset.get_argument(changeset, :seen)
    dearer? = Amount.compare(Changeset.get_attribute(changeset, :total), order.total) == :gt

    case {may(changeset, order), seen in [nil, order.version]} do
      {:ok, true} ->
        changeset
        |> Changeset.put_context(:order_before, order)
        |> Changeset.force_change_attribute(:version, order.version + 1)
        |> Changeset.force_change_attribute(:units, Bought.units(changeset))
        |> asks_again(dearer?)

      {:ok, false} ->
        Changeset.add_error(changeset, field: :lines, message: meanwhile())

      {{:refuse, sentence}, _seen} ->
        Changeset.add_error(changeset, field: :lines, message: sentence)
    end
  end

  defp may(changeset, %{stage: :packed, total: total} = order) do
    same? =
      Amount.same?(Changeset.get_attribute(changeset, :total), total) and
        units(Changeset.get_argument(changeset, :lines)) == units(lines(order))

    if same?, do: Changing.may_move(order), else: Changing.may(order)
  end

  defp may(_changeset, order), do: Changing.may(order)

  defp units(lines), do: lines |> Enum.map(&{Map.get(&1, :id), &1.quantity}) |> Enum.sort()

  defp lines(%{id: id, site_id: site_id}) do
    OrderLine
    |> Ash.Query.filter(order_id == ^id)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  defp asks_again(changeset, true),
    do: Changeset.force_change_attribute(changeset, :goes_on_unpaid_at, nil)

  defp asks_again(changeset, false), do: changeset

  defp meanwhile,
    do:
      dgettext(
        "errors",
        "Somebody changed this order while you did. Look at it as it is now, and change it again."
      )

  defp written(%{context: %{order_before: before}} = changeset, order, actor) do
    lines = Changeset.get_argument(changeset, :lines)

    facts = %{
      "total_before" => Amount.kept(before.total),
      "total" => Amount.kept(order.total)
    }

    with :ok <- gone(order, lines),
         :ok <- kept(order, lines),
         :ok <- Bought.lines(order, lines),
         {:ok, _hold} <- stock(order, lines),
         {:ok, _event} <-
           Happened.write(order, :changed, Map.put(Happened.done_by(actor), :facts, facts)) do
      {:ok, order}
    else
      {:error, error} -> refused(Taking.refusal(error))
    end
  end

  defp refused({:refuse, sentence}),
    do: {:error, Ash.Error.Changes.InvalidChanges.exception(fields: [:lines], message: sentence)}

  defp refused(error), do: error

  defp gone(%{id: id, site_id: site_id}, lines) do
    ids = for %{id: "" <> _ = line_id} <- lines, do: line_id

    OrderLine
    |> Ash.Query.filter(order_id == ^id and id not in ^ids)
    |> Ash.bulk_destroy(:system_drop, %{}, opts(site_id))
    |> done()
  end

  defp kept(%{id: id, site_id: site_id}, lines) do
    lines
    |> Enum.with_index()
    |> Enum.filter(fn {line, _place} -> match?(%{id: "" <> _}, line) end)
    |> Enum.reduce_while(:ok, fn {line, place}, :ok ->
      amounts = Map.take(line, [:quantity, :discount, :tax, :total])

      OrderLine
      |> Ash.Query.filter(order_id == ^id and id == ^line.id)
      |> Ash.bulk_update(:system_amend, Map.put(amounts, :position, place), opts(site_id))
      |> done()
      |> case do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end

  defp stock(%{id: id, site_id: site_id}, lines) do
    lines
    |> Enum.filter(& &1.variant_id)
    |> Enum.map(&Map.take(&1, [:variant_id, :quantity]))
    |> Stock.retake(site_id, order: id)
  end

  defp opts(site_id),
    do: [tenant: site_id, authorize?: false, return_errors?: true, strategy: [:atomic, :stream]]

  defp done(%{status: :success}), do: :ok
  defp done(%{errors: errors}), do: {:error, Ash.Error.to_error_class(errors)}
end
