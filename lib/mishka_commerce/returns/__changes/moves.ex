# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Changes.Moves do
  @moduledoc """
  Moves a return on, or back (`MishkaCommerce.Returns.Return`). It holds the order, then reads the return again and judges the state it
  finds, so what somebody else did a moment ago is not done twice.

  What came back is for sale again in the same transaction, unless it was broken or wrong, and Undo takes it off the shelf again. That is
  refused once somebody bought it.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Catalogue.Variant
  alias MishkaCommerce.{Mail, Stock}
  alias MishkaCommerce.Orders.Changes.Happened
  alias MishkaCommerce.Orders.Counting
  alias MishkaCommerce.Returns.{Postage, Rules, Ways}
  alias MishkaCommerce.Stock.Ledger

  @from %{
    approve: [:asked],
    choose: [:asked, :approved, :received],
    decline: [:asked],
    take_back_approval: [:approved, :received],
    receive: [:approved],
    not_received: [:received]
  }

  @impl true
  def init(opts),
    do: if(is_map_key(@from, opts[:does]), do: {:ok, opts}, else: {:error, "does: is unknown"})

  @impl true
  def change(changeset, opts, %{actor: actor}) do
    changeset
    |> Changeset.before_action(&held(&1, opts[:does]))
    |> Changeset.after_action(&done(opts[:does], &1, &2, actor))
  end

  defp held(%{valid?: false} = changeset, _does), do: changeset

  defp held(%{data: %{id: id, order_id: order_id, site_id: site_id}} = changeset, does) do
    order = Counting.locked(order_id, site_id)

    now =
      Ash.get!(changeset.resource, id, tenant: site_id, authorize?: false, lock: :for_update)

    changeset =
      %{changeset | data: now} |> Changeset.put_context(:commerce_return, %{order: order})

    cond do
      now.state not in @from[does] -> refused(changeset, wrong(now.state))
      sentence = wrong(does, now) -> refused(changeset, sentence)
      true -> moved(does, changeset, now)
    end
  end

  defp refused(changeset, sentence),
    do: Changeset.add_error(changeset, field: :state, message: sentence)

  defp wrong(:asked), do: dgettext("errors", "This return waits for an answer.")
  defp wrong(:approved), do: dgettext("errors", "This return is approved already.")
  defp wrong(:declined), do: dgettext("errors", "This return is declined.")
  defp wrong(:received), do: dgettext("errors", "It came back already.")
  defp wrong(:settling), do: dgettext("errors", "The money is on its way already.")
  defp wrong(:settled), do: dgettext("errors", "This return is settled.")

  defp wrong(:take_back_approval, %{state: :received} = return),
    do: if(comes_back?(return.way_back), do: wrong(:received))

  defp wrong(:not_received, return),
    do: if(not comes_back?(return.way_back), do: dgettext("errors", "Nothing had to come back."))

  defp wrong(_does, _return), do: nil

  defp comes_back?(key) do
    case Ways.find(key) do
      %{comes_back: comes_back?} -> comes_back?
      nil -> true
    end
  end

  defp moved(:approve, changeset, return) do
    now = DateTime.utc_now()
    changeset = Changeset.force_change_attribute(changeset, :approved_at, now)

    if comes_back?(return.way_back),
      do: AshStateMachine.transition_state(changeset, :approved),
      else: arrived(changeset, now, false)
  end

  defp moved(:decline, changeset, _return) do
    changeset
    |> Changeset.force_change_attribute(:declined_at, DateTime.utc_now())
    |> AshStateMachine.transition_state(:declined)
  end

  defp moved(:receive, changeset, return),
    do: arrived(changeset, DateTime.utc_now(), restock?(changeset, return))

  defp moved(:not_received, changeset, _return) do
    changeset
    |> Changeset.force_change_attributes(%{received_at: nil, restocked: nil})
    |> AshStateMachine.transition_state(:approved)
  end

  defp moved(:take_back_approval, changeset, _return) do
    changeset
    |> Changeset.force_change_attributes(%{approved_at: nil, received_at: nil, restocked: nil})
    |> AshStateMachine.transition_state(:asked)
  end

  defp moved(:choose, changeset, %{state: state} = return) do
    key = Changeset.get_attribute(changeset, :way_back)
    way = Ways.find(key)

    cond do
      way == nil ->
        Changeset.add_error(changeset,
          field: :way_back,
          message: dgettext("errors", "Choose one of the ways to send it back.")
        )

      key == return.way_back or state == :asked ->
        postage(changeset, way, return)

      state == :approved and way.comes_back ->
        postage(changeset, way, return)

      state == :approved ->
        changeset |> postage(way, return) |> arrived(DateTime.utc_now(), false)

      true ->
        refused(changeset, wrong(state))
    end
  end

  defp arrived(changeset, now, restocked?) do
    changeset
    |> Changeset.force_change_attributes(%{received_at: now, restocked: restocked?})
    |> AshStateMachine.transition_state(:received)
  end

  defp restock?(changeset, %{faulty: faulty?, test: test?, site_id: site_id}) do
    wanted = Changeset.get_argument(changeset, :restock)
    wanted = if is_nil(wanted), do: Rules.on?(:restock, site_id), else: wanted
    wanted and not faulty? and not test?
  end

  defp postage(changeset, way, %{way_back: before, faulty: faulty?, items: items} = return) do
    if way.key == before or Changeset.changing_attribute?(changeset, :postage) do
      changeset
    else
      back = Postage.back(way, faulty?, items.currency, return.site_id)
      Changeset.force_change_attribute(changeset, :postage, back)
    end
  end

  defp done(:choose, _changeset, return, _actor), do: {:ok, return}

  defp done(does, %{context: %{commerce_return: %{order: order}}}, return, actor) do
    with {:ok, _moves} <- shelf(does, return, actor),
         {:ok, _event} <- history(does, order, return, actor),
         {:ok, _letter} <- letter(does, return),
         do: {:ok, return}
  end

  defp history(does, order, return, actor) do
    facts = %{"what" => what(does, return)}
    Happened.write(order, :return, Map.put(Happened.done_by(actor), :facts, facts))
  end

  defp what(:approve, _return), do: "approved"
  defp what(:decline, _return), do: "declined"
  defp what(:receive, %{restocked: true}), do: "came_back"
  defp what(:receive, _return), do: "written_off"
  defp what(:not_received, _return), do: "not_back"
  defp what(:take_back_approval, _return), do: "unapproved"

  defp shelf(:receive, %{restocked: true, site_id: site_id} = return, actor) do
    source = Ledger.next({"return", return.id}, site_id)
    return |> on_shelf() |> Stock.put_back(site_id, source: source, actor_id: actor && actor.id)
  end

  defp shelf(:not_received, %{id: id, site_id: site_id}, actor) do
    case Ledger.of_source({"return", id}, site_id) do
      [] ->
        {:ok, []}

      [%{group_id: group_id} | _others] ->
        Stock.take_back(group_id, site_id, actor_id: actor && actor.id)
    end
  end

  defp shelf(_does, _return, _actor), do: {:ok, []}

  defp on_shelf(%{site_id: site_id} = return) do
    %{lines: lines} = Ash.load!(return, :lines, tenant: site_id, authorize?: false)
    ids = for %{variant_id: "" <> id} <- lines, do: id

    there =
      Variant
      |> Ash.Query.filter(id in ^ids)
      |> Ash.Query.select([:id])
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> MapSet.new(& &1.id)

    Enum.filter(lines, &(&1.variant_id in there))
  end

  defp letter(:approve, return) do
    Mail.post(return.site_id, "retok", %{
      once: "#{return.id}:#{DateTime.to_unix(return.approved_at, :microsecond)}",
      order_id: return.order_id,
      link: return.label_url
    })
  end

  defp letter(:decline, return) do
    Mail.post(return.site_id, "retno", %{
      once: return.id,
      order_id: return.order_id,
      words: %{"reason" => return.decline_reason}
    })
  end

  defp letter(_does, _return), do: {:ok, nil}
end
