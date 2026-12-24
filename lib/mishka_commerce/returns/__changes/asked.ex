# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Changes.Asked do
  @moduledoc """
  Writes down what is asked to be sent back, under the lock of its order, so two at once never ask for one piece twice.

  With `by: :buyer` the rules of the store are kept (`MishkaCommerce.Returns.Rules`), and what they do not allow is refused with its
  reason. A person of the store may take back what is late, and in a way or for a thing the page does not offer: the return says that it
  is late.

  A store that approves by itself has it approved after the commit, while it was asked for in time. A plugin that refuses that leaves
  the return for a person.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Delivery.Follow
  alias MishkaCommerce.Orders.Changes.Happened
  alias MishkaCommerce.Returns.{Delivered, Postage, Reasons, ReturnLine, Rules, Ways}

  @impl true
  def change(changeset, opts, %{actor: actor}) do
    changeset
    |> Changeset.before_action(&asked(&1, opts[:by]))
    |> Changeset.after_action(&written(&1, &2, actor))
    |> Changeset.after_transaction(&by_itself/2)
  end

  defp asked(%{valid?: false} = changeset, _by), do: changeset

  defp asked(%{tenant: site_id} = changeset, by) do
    with {:ok, order} <- order(changeset, site_id),
         {:ok, reason} <- reason(changeset, site_id),
         {:ok, way} <- way(changeset, by, site_id),
         {:ok, wants} <- wants(changeset, by, site_id),
         %{at: at, pieces: pieces} = Delivered.of(order),
         day = day(at),
         :ok <- in_time(by, day, site_id),
         {:ok, chosen} <- chosen(pieces, Changeset.get_argument(changeset, :pieces)),
         :ok <- taken(by, reason, chosen, order, day, site_id) do
      noted(changeset, by, %{
        order: order,
        reason: reason,
        way: way,
        wants: wants,
        day: day,
        chosen: chosen
      })
    else
      {:error, field, sentence} -> Changeset.add_error(changeset, field: field, message: sentence)
    end
  end

  defp order(changeset, site_id) do
    case Follow.order(Changeset.get_attribute(changeset, :order_id), site_id, lock?: true) do
      nil -> {:error, :order_id, dgettext("errors", "This order is not one of the store.")}
      order -> {:ok, order}
    end
  end

  defp reason(changeset, site_id) do
    case Reasons.find(Changeset.get_attribute(changeset, :reason), site_id) do
      nil -> {:error, :reason, dgettext("errors", "Choose one of the reasons.")}
      reason -> {:ok, reason}
    end
  end

  defp way(changeset, by, site_id) do
    offered = Ways.offered(site_id)
    wanted = Changeset.get_attribute(changeset, :way_back)

    cond do
      is_nil(wanted) and offered != [] -> {:ok, hd(offered)}
      way = Enum.find(offered, &(&1.key == wanted)) -> {:ok, way}
      way = by == :person && Ways.find(wanted) -> {:ok, way}
      true -> {:error, :way_back, dgettext("errors", "Choose one of the ways to send it back.")}
    end
  end

  defp wants(changeset, by, site_id) do
    wants = Changeset.get_attribute(changeset, :wants) || :money

    if by == :person or wants in Rules.wants(site_id),
      do: {:ok, wants},
      else: {:error, :wants, dgettext("errors", "The shop does not offer this.")}
  end

  defp day(nil), do: nil
  defp day(at), do: DateTime.utc_now() |> DateTime.diff(at, :day) |> max(0)

  defp in_time(:person, _day, _site_id), do: :ok

  defp in_time(:buyer, day, site_id) do
    case Rules.days(site_id) do
      0 ->
        {:error, :order_id, dgettext("errors", "This shop takes nothing back.")}

      days when is_integer(day) and day > days ->
        {:error, :order_id, dgettext("errors", "The days to send it back are over.")}

      _in_time ->
        :ok
    end
  end

  defp chosen([], _given),
    do:
      {:error, :pieces, dgettext("errors", "The buyer does not have anything of this order yet.")}

  defp chosen(pieces, given) do
    wanted =
      Enum.reduce(given, %{}, fn %{line_id: id, quantity: units}, all ->
        Map.update(all, id, units, &(&1 + units))
      end)

    known = Map.new(pieces, &{&1.line.id, &1})

    cond do
      Enum.any?(Map.keys(wanted), &(not is_map_key(known, &1))) ->
        {:error, :pieces, dgettext("errors", "The buyer does not have this.")}

      over = Enum.find(pieces, &(Map.get(wanted, &1.line.id, 0) > &1.left)) ->
        {:error, :pieces, too_many(over)}

      true ->
        {:ok, for(%{line: %{id: id}} = one <- pieces, units = wanted[id], do: {one, units})}
    end
  end

  defp too_many(%{left: 0, line: %{name: name}}),
    do: dgettext("errors", "All of {$name} is sent back already.", name: name)

  defp too_many(%{left: left, line: %{name: name}}) do
    dgettext("errors", "Only {$count :number} of {$name} can still be sent back.",
      count: left,
      name: name
    )
  end

  defp taken(:person, _reason, _chosen, _order, _day, _site_id), do: :ok

  defp taken(:buyer, reason, chosen, order, day, site_id) do
    Enum.find_value(chosen, :ok, fn {%{line: line}, units} ->
      about = %{
        order_id: order.id,
        product_id: line.product_id,
        variant_id: line.variant_id,
        quantity: units,
        days: day
      }

      sentence = Reasons.refusal(reason, about, site_id)
      sentence && {:error, :reason, sentence}
    end)
  end

  defp noted(%{tenant: site_id} = changeset, by, about) do
    %{order: order, reason: reason, way: way, wants: wants, chosen: chosen} = about
    nothing = Amount.of(order.total.currency, 0)
    lines = Enum.map(chosen, fn {piece, units} -> line(piece, units, order) end)

    changeset
    |> Changeset.force_change_attributes(%{
      customer_id: order.customer_id,
      test: order.test,
      asked_by: by,
      reason_label: reason.label,
      faulty: reason.faulty,
      wants: wants,
      asked_wants: wants,
      way_back: way.key,
      asked_way: way.key,
      day: about.day,
      days: Rules.days(site_id),
      items: Amount.total(Enum.map(lines, & &1.amount), order.total.currency),
      postage: Postage.back(way, reason.faulty, order.total.currency, site_id),
      delivery_back: if(reason.faulty, do: Delivered.postage(order), else: nothing)
    })
    |> Changeset.put_context(:commerce_return, %{order: order, lines: lines})
  end

  defp line(%{line: line} = piece, units, order) do
    line
    |> Map.take([:position | ReturnLine.kept()])
    |> Map.merge(%{
      order_line_id: line.id,
      bought: line.quantity,
      quantity: units,
      amount: Delivered.worth(piece, units, order)
    })
  end

  defp written(%{context: %{commerce_return: %{order: order, lines: lines}}}, return, actor) do
    scope = [tenant: return.site_id, authorize?: false]

    for line <- lines,
        do:
          Ash.create!(
            ReturnLine,
            Map.put(line, :return_id, return.id),
            [action: :system_write] ++ scope
          )

    by = if return.asked_by == :buyer, do: %{by: :buyer}, else: Happened.done_by(actor)

    with {:ok, _event} <-
           Happened.write(order, :return, Map.put(by, :facts, %{"what" => "asked"})),
         do: {:ok, Ash.load!(return, [:lines], scope)}
  end

  defp by_itself(_changeset, {:ok, %{day: day, days: days, site_id: site_id} = return}) do
    if is_integer(day) and day <= days and Rules.on?(:approve, site_id) do
      case Ash.update(return, %{}, action: :system_approve, tenant: site_id, authorize?: false) do
        {:ok, approved} -> {:ok, approved}
        {:error, _waits_for_a_person} -> {:ok, return}
      end
    else
      {:ok, return}
    end
  end

  defp by_itself(_changeset, refused), do: refused
end
