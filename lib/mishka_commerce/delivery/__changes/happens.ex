# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.Happens do
  @moduledoc """
  What a person does to a parcel that is there: `change {Happens, does: :hand_over}`. The order is locked first and the parcel is read again under that lock, so of two
  who press at once one does it, and the other is told that it is done.

  In the one transaction the pieces leave the shelf or go back on it, the parcel keeps what happened (`MishkaCommerce.Delivery.TrackingEvent`), the history
  of the order says it, the emails hear it (`MishkaCommerce.Delivery.Signals`) and the order follows (`MishkaCommerce.Delivery.Follow`).
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.{Follow, Leaving, Quiet, Shipment, Signals, TrackingEvent}
  alias MishkaCommerce.Orders.Changes.Happened

  @event [:mishka_cms, :commerce_delivery, :parcel]
  @kinds %{
    hand_over: :picked_up,
    take_back: :taken_back,
    open: :opened,
    give: :given,
    arrive: :delivered,
    not_arrived: :not_arrived,
    lose: :lost,
    come_back: :back
  }
  @unsays %{
    take_back: TrackingEvent.scans() -- [:label, :note],
    not_arrived: [:delivered]
  }
  @needs_free [:open, :take_back, :not_arrived]
  @needs_all [:hand_over, :give]

  @impl true
  def change(%{context: context} = changeset, opts, %{actor: actor}) do
    does = opts[:does]
    by_order? = context[:commerce_by_order] == true

    changeset
    |> then(
      &if(by_order?,
        do: &1,
        else: Changeset.before_transaction(&1, fn one -> asked(one, does) end)
      )
    )
    |> Changeset.before_action(&happens(&1, does, actor))
    |> Changeset.after_action(&happened(&1, &2, does, actor))
  end

  defp asked(%{valid?: false} = changeset, _does), do: changeset

  defp asked(%{data: %{id: id, order_id: order_id, site_id: site_id}} = changeset, does) do
    order = Follow.order(order_id, site_id)
    parcels = Follow.parcels(order_id, site_id)

    with %{} = parcel <- Enum.find(parcels, &(&1.id == id)),
         :ok <- may(does, order),
         {:ok, to} <- to(does, parcel),
         after_it = Enum.map(parcels, &if(&1.id == id, do: %{&1 | state: to}, else: &1)),
         {:ok, asked} <- Follow.ask(order, after_it) do
      Changeset.set_context(changeset, %{commerce_parcel_asked: asked})
    else
      {:error, error} -> Changeset.add_error(changeset, error)
    end
  end

  defp may(does, order) when does in @needs_all, do: Follow.may(order)
  defp may(does, order) when does in @needs_free, do: Follow.free(order)
  defp may(_what_is_so, _order), do: :ok

  defp happens(%{valid?: false} = changeset, _does, _actor), do: changeset

  defp happens(changeset, does, _actor) do
    {order, %{data: parcel} = changeset} = locked(changeset)

    with :ok <- may(does, order),
         {:ok, to} <- to(does, parcel),
         :ok <- fits(does, changeset, parcel) do
      changeset
      |> Changeset.set_context(%{commerce_parcel_from: parcel.state})
      |> Changeset.force_change_attributes(facts(does, parcel))
      |> AshStateMachine.transition_state(to)
    else
      {:error, error} -> Changeset.add_error(changeset, error)
    end
  end

  @doc "The order of the changeset, locked, and the changeset about the parcel as it is now."
  @spec locked(Changeset.t()) :: {struct(), Changeset.t()}
  def locked(%{data: %{id: id, order_id: order_id, site_id: site_id}} = changeset) do
    order = Follow.order(order_id, site_id, lock?: true)
    parcel = Ash.get!(Shipment, id, tenant: site_id, authorize?: false, lock: :for_update)
    {order, %{changeset | data: parcel}}
  end

  defp to(:hand_over, %{way: :sent, state: :packed}), do: {:ok, :on_its_way}
  defp to(:take_back, %{state: :on_its_way}), do: {:ok, :packed}
  defp to(:open, %{state: :packed}), do: {:ok, :opened}
  defp to(:give, %{way: :pickup, state: :packed}), do: {:ok, :delivered}

  defp to(:arrive, %{way: :sent, state: state}) when state in [:on_its_way, :out, :lost],
    do: {:ok, :delivered}

  defp to(:not_arrived, %{state: :delivered, way: :sent}), do: {:ok, :on_its_way}
  defp to(:not_arrived, %{state: :delivered, way: :pickup}), do: {:ok, :packed}
  defp to(:lose, %{state: state}) when state in [:on_its_way, :out], do: {:ok, :lost}
  defp to(:come_back, %{state: state}) when state in [:on_its_way, :out, :lost], do: {:ok, :back}
  defp to(:come_back, %{state: :delivered, way: :sent}), do: {:ok, :back}

  defp to(:hand_over, %{way: :pickup}),
    do: Follow.refused(gettext("The buyer fetches this one. Hand it over with their code."))

  defp to(:give, %{way: :sent}), do: Follow.refused(gettext("A courier takes this one."))

  defp to(_does, _somewhere_else),
    do: Follow.refused(gettext("Somebody did this meanwhile. Look at it again."))

  defp fits(:give, changeset, %{code: code}) do
    said = changeset |> Changeset.get_argument(:code) |> to_string() |> String.replace(~r/\D/, "")

    cond do
      Changeset.get_argument(changeset, :without_code) -> :ok
      code != nil and Plug.Crypto.secure_compare(said, code) -> :ok
      said == "" -> Follow.refused(gettext("Type the code the buyer has in their email."), :code)
      true -> Follow.refused(gettext("This is not the code of this parcel."), :code)
    end
  end

  defp fits(does, _changeset, %{id: id, site_id: site_id})
       when is_map_key(@unsays, does) do
    said = @unsays[does]

    heard? =
      TrackingEvent
      |> Ash.Query.filter(shipment_id == ^id and by == :courier and kind in ^said)
      |> Ash.exists?(tenant: site_id, authorize?: false)

    if heard?,
      do:
        Follow.refused(gettext("The courier said something of it since, so it stays as it is.")),
      else: :ok
  end

  defp fits(_does, _changeset, _parcel), do: :ok

  defp facts(:hand_over, parcel) do
    now = DateTime.utc_now()

    %{
      handed_at: now,
      seen_at: now,
      quiet_from: Quiet.from(now, parcel),
      look_at: Quiet.look_at(now, parcel)
    }
  end

  defp facts(:take_back, _parcel),
    do: %{handed_at: nil, seen_at: nil, quiet_from: nil, quiet_at: nil, look_at: nil}

  defp facts(:give, _parcel) do
    now = DateTime.utc_now()
    %{handed_at: now, seen_at: now, delivered_at: now}
  end

  defp facts(:not_arrived, %{way: :pickup}), do: %{handed_at: nil, delivered_at: nil}

  defp facts(:not_arrived, parcel),
    do: %{delivered_at: nil, quiet_from: Quiet.from(DateTime.utc_now(), parcel)}

  defp facts(:arrive, _parcel) do
    now = DateTime.utc_now()
    %{delivered_at: now, seen_at: now, quiet_from: nil, look_at: nil}
  end

  defp facts(does, _parcel) when does in [:lose, :come_back],
    do: %{seen_at: DateTime.utc_now(), quiet_from: nil}

  defp facts(:open, _parcel), do: %{label_wanted_at: nil}

  defp happened(%{context: %{commerce_parcel_from: from}} = changeset, parcel, does, actor) do
    with {:ok, parcel} <- Leaving.moved(parcel, from, actor),
         do: told(changeset, parcel, from, @kinds[does], actor)
  end

  @doc "Writes what a person did to `parcel` everywhere it is kept, and lets the order follow."
  @spec told(Changeset.t(), struct(), atom() | nil, atom(), map() | nil) ::
          {:ok, struct()} | {:error, term()}
  def told(%{context: context} = changeset, parcel, from, kind, actor) do
    now = DateTime.utc_now()
    by = Happened.done_by(actor)
    words = Changeset.get_argument(changeset, :words)
    by_order? = context[:commerce_by_order] == true

    with {:ok, _event} <-
           wrote(
             parcel,
             Map.merge(by, %{kind: kind, at: now, words: words, key: Ash.UUIDv7.generate()})
           ),
         :ok <- if(by_order?, do: :ok, else: history(parcel, kind, by, words)),
         :ok <- emit(changeset, parcel, from, now),
         :ok <-
           if(by_order?, do: :ok, else: follow(parcel, context[:commerce_parcel_asked], actor)) do
      {:ok, Ash.Resource.put_metadata(parcel, :parcel_moved, %{from: from, kind: kind})}
    end
  end

  defp follow(%{order_id: order_id, site_id: site_id}, asked, actor),
    do: Follow.follow(order_id, site_id, asked, actor)

  @doc "One more line of what happened to the parcel."
  @spec wrote(struct(), map()) :: {:ok, struct()} | {:error, term()}
  def wrote(%{id: id, site_id: site_id}, about) do
    TrackingEvent
    |> Changeset.for_create(:system_write, Map.put(about, :shipment_id, id),
      tenant: site_id,
      authorize?: false
    )
    |> Ash.create()
  end

  @doc "The line of it in the history of the order."
  @spec history(struct(), atom(), map(), String.t() | nil) :: :ok | {:error, term()}
  def history(%{order_id: order_id, site_id: site_id, part: part}, kind, by, words \\ nil) do
    order = Follow.order(order_id, site_id)
    facts = %{"what" => to_string(kind), "parcel" => part}

    with {:ok, _event} <-
           Happened.write(order, :parcel, Map.merge(by, %{facts: facts, words: words})),
         do: :ok
  end

  @doc "Tells the rest of Commerce, in the transaction, that the parcel moved, and counts it."
  @spec emit(Changeset.t(), struct(), atom() | nil, DateTime.t()) :: :ok | {:error, term()}
  def emit(changeset, %{state: to} = parcel, from, at) do
    :telemetry.execute(@event, %{count: 1}, %{
      site_id: parcel.site_id,
      from: from,
      to: to,
      test: parcel.test
    })

    Ash.Signals.emit(
      changeset,
      Signals,
      :shipment_moved,
      %{
        shipment_id: parcel.id,
        order_id: parcel.order_id,
        test: parcel.test,
        from: from,
        to: to,
        at: at
      },
      authorize?: false
    )
  end
end
