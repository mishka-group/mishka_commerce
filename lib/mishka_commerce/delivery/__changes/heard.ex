# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.Heard do
  @moduledoc """
  What a courier says of a parcel. Each thing is written once, by its `key`, and only what is newer than all that is known moves the parcel, so scans that come twice, late or
  in another order end in the same place.

  A parcel the buyer has stays there: nothing but its way back changes that. A scan of one that nobody handed over in the shop says that it left, so its pieces leave the shelf
  then. When the shelf has fewer, the parcel is on its way all the same and waits to be settled (`MishkaCommerce.Delivery.Leaving`).

  It happened already, so an order on hold hides nothing of it, and nobody is asked.
  """

  use Ash.Resource.Change

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.Changes.Happens
  alias MishkaCommerce.Delivery.{Follow, Leaving, Quiet, TrackingEvent}

  @to %{
    picked_up: :on_its_way,
    moving: :on_its_way,
    missed: :on_its_way,
    out: :out,
    delivered: :delivered,
    given: :delivered,
    back: :back,
    lost: :lost
  }
  @kinds Map.keys(@to)

  @impl true
  def change(changeset, _opts, _context) do
    changeset
    |> Changeset.before_action(&heard/1)
    |> Changeset.after_action(&written/2)
  end

  defp heard(%{valid?: false} = changeset), do: changeset

  defp heard(changeset) do
    {_order, %{data: parcel} = changeset} = Happens.locked(changeset)
    known = known(parcel)
    keys = MapSet.new(known, & &1.key)
    now = DateTime.utc_now()

    new =
      changeset
      |> Changeset.get_argument(:scans)
      |> Enum.map(&%{&1 | at: Enum.min([&1.at, now], DateTime)})
      |> Enum.reject(&(&1.key in keys))
      |> Enum.uniq_by(& &1.key)

    to = stands(parcel, new, known)

    changeset
    |> Changeset.set_context(%{commerce_scans: new, commerce_parcel_from: parcel.state})
    |> Changeset.force_change_attributes(facts(parcel, to, new))
    |> expected()
    |> AshStateMachine.transition_state(to || parcel.state)
  end

  defp known(%{id: id, site_id: site_id}) do
    TrackingEvent
    |> Ash.Query.filter(shipment_id == ^id)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  defp stands(%{state: :opened}, _new, _known), do: nil

  defp stands(%{state: state}, new, known) do
    with [_one | _more] = moving <- Enum.filter(new, &(&1.kind in @kinds)),
         newest = Enum.max_by(moving, &{DateTime.to_unix(&1.at, :microsecond), rank(&1.kind)}),
         true <- Enum.all?(known, &(&1.kind not in @kinds or not later?(&1, newest))),
         to when to != state <- @to[newest.kind],
         true <- state not in [:delivered, :back] or to == :back do
      to
    else
      _nothing_new -> nil
    end
  end

  defp later?(%{at: at}, %{at: than}), do: DateTime.compare(at, than) == :gt

  defp rank(kind),
    do:
      Enum.find_index(
        [:picked_up, :moving, :missed, :out, :lost, :delivered, :back],
        &(&1 == kind)
      ) || 0

  defp facts(_parcel, _to, []), do: %{}

  defp facts(parcel, to, new) do
    seen = new |> Enum.map(& &1.at) |> Enum.max(DateTime)
    seen = Enum.max([seen, parcel.seen_at || seen], DateTime)
    state = to || parcel.state
    road? = state in [:on_its_way, :out]

    %{
      seen_at: seen,
      quiet_from: if(road?, do: Quiet.from(seen, parcel)),
      look_at: if(road? or state == :packed, do: parcel.look_at)
    }
    |> Map.merge(if(road?, do: %{quiet_at: nil}, else: %{}))
    |> Map.merge(left(parcel, to, new))
    |> Map.merge(if(to == :delivered, do: %{delivered_at: at(new, :delivered)}, else: %{}))
  end

  defp left(%{state: :packed}, to, new) when to != nil do
    first = new |> Enum.filter(&(&1.kind in @kinds)) |> Enum.map(& &1.at) |> Enum.min(DateTime)
    %{handed_at: first, label_wanted_at: nil}
  end

  defp left(_left_before, _to, _new), do: %{}

  defp at(new, kind),
    do: new |> Enum.filter(&(&1.kind == kind)) |> Enum.map(& &1.at) |> Enum.max(DateTime)

  defp expected(changeset) do
    case Changeset.get_argument(changeset, :expected_at) do
      nil -> changeset
      day -> Changeset.force_change_attribute(changeset, :expected_at, day)
    end
  end

  defp written(
         %{context: %{commerce_scans: scans, commerce_parcel_from: from}} = changeset,
         parcel
       ) do
    with :ok <- all(scans, parcel), do: moved(changeset, parcel, from)
  end

  defp all(scans, parcel) do
    Enum.reduce_while(scans, :ok, fn scan, :ok ->
      about =
        scan
        |> Map.from_struct()
        |> Map.take([:key, :kind, :place, :words, :at])
        |> Map.put(:by, :courier)

      case Happens.wrote(parcel, about) do
        {:ok, _event} -> {:cont, :ok}
        {:error, error} -> {:halt, {:error, error}}
      end
    end)
  end

  defp moved(_changeset, %{state: from} = parcel, from), do: {:ok, parcel}

  defp moved(changeset, %{state: to} = parcel, from) do
    kind = %{delivered: :delivered, back: :back, lost: :lost, out: :out}[to] || :picked_up

    with {:ok, parcel} <- Leaving.left(parcel, from),
         :ok <- Happens.history(parcel, kind, %{by: :system, actor_id: nil}),
         :ok <- Happens.emit(changeset, parcel, from, DateTime.utc_now()),
         :ok <- Follow.follow(parcel.order_id, parcel.site_id, :told, nil) do
      {:ok, Ash.Resource.put_metadata(parcel, :parcel_moved, %{from: from, kind: kind})}
    end
  end
end
