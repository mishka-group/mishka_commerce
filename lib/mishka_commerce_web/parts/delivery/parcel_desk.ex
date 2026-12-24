# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.ParcelDesk do
  @moduledoc """
  One parcel as the person at the desk sees it: what to do next, what they may do to it, what of the order is not in it, and for who may see orders the buyer's page of it.
  `of/2` reads it and the page draws it. A button the person may not press is not in it; the resource refuses it too.
  """

  use GuardedStruct
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Delivery.{Couriers, Follow, Resend, Shipment}
  alias MishkaCommerce.Delivery.Helpers.Parcels
  alias MishkaCommerce.Mail.{Letter, Links}
  alias MishkaCommerceWeb.Parts.Delivery.{ParcelMoves, ParcelWords}

  guardedstruct do
    sub_field :next, struct() do
      field :event, String.t(), enforce: true
      field :label, String.t(), enforce: true
      field :icon, String.t(), enforce: true
    end

    field :can, list(atom()), default: [], doc: "What the person may do to it now, by name."
    field :left, integer(), default: 0, doc: "How many pieces of its order no parcel has."
    field :others, list(struct()), default: [], doc: "The other parcels of its order."
    field :letter, struct(), doc: "The last email the buyer got of it."
    field :page, String.t(), doc: "Where the buyer looks at the order."
    field :resend, atom(), default: :no, doc: "`:yes`, `:no`, or `:done`."
  end

  @doc "The parcel of the page as `user` sees it, loaded as the page does."
  @spec of(struct(), map()) :: t()
  def of(%{order_id: order_id, site_id: site_id} = parcel, user) do
    %{lines: lines} = Follow.order(order_id, site_id)
    parcels = Follow.parcels(order_id, site_id)
    order? = ParcelMoves.may?(user, :order)
    letter = if order?, do: letter(parcel)

    {:ok, desk} =
      %{
        next: next(parcel),
        can: can(parcel, user, letter),
        left: lines |> Parcels.left(parcels) |> Enum.sum_by(&elem(&1, 1)),
        others: Enum.reject(parcels, &(&1.id == parcel.id or &1.state == :opened)),
        letter: letter,
        page: letter && letter.key && Links.order(letter.key, letter.language, site_id),
        resend: resend(parcel, user)
      }
      |> Map.reject(fn {_name, value} -> is_nil(value) end)
      |> builder()

    desk
  end

  @doc "The one main button of the parcel, or nil."
  @spec next(struct()) :: map() | nil
  def next(%{order_state: :on_hold}), do: nil
  def next(%{order_money: :refunded, state: :packed}), do: nil

  def next(%{state: :packed, way: :pickup}),
    do: %{event: "ask_give", label: gettext("Hand it to the buyer"), icon: "store"}

  def next(%{state: :packed, carrier_name: nil}),
    do: %{event: "ask_hand_over", label: gettext("Hand over to the courier"), icon: "truck"}

  def next(%{state: :packed, carrier_name: name}),
    do: %{
      event: "ask_hand_over",
      label: gettext("Hand over to {$courier}", courier: name),
      icon: "truck"
    }

  def next(%{way: :sent, state: state}) when state in [:on_its_way, :out, :lost],
    do: %{event: "ask_arrive", label: gettext("Mark as delivered"), icon: "check"}

  def next(_over), do: nil

  @doc "Why a packed parcel must not go now, or nil."
  @spec why_not(struct()) :: String.t() | nil
  def why_not(%{order_state: :ended}), do: gettext("The order is canceled")

  def why_not(%{order_money: :refunded}),
    do: gettext("All the money of the order went back to the buyer")

  def why_not(%{order_state: :on_hold}), do: gettext("The order is on hold")
  def why_not(_goes_on), do: nil

  defp can(parcel, user, letter) do
    for {what, true} <-
          here(parcel) ++ label(parcel) ++ gone(parcel) ++ of_order(parcel, user, letter),
        do: what
  end

  defp here(%{state: state, order_state: order_state, label_ref: label}) do
    packed? = state == :packed and order_state != :ended
    [open: packed?, weigh: packed? and is_nil(label)]
  end

  defp label(%{state: state, way: way, label_ref: label} = parcel) do
    not_there? = state in [:packed | Shipment.on_the_road()]

    [
      number: way == :sent and not_there? and is_nil(label),
      label: unlabelled?(parcel) and Couriers.selling(parcel.site_id) != [],
      print: not_there? and not is_nil(label)
    ]
  end

  defp unlabelled?(
         %{test: false, state: :packed, way: :sent, label_ref: nil, tracking_number: nil} = parcel
       ),
       do:
         is_nil(parcel.label_wanted_at) and parcel.order_state != :ended and
           parcel.order_money != :refunded

  defp unlabelled?(_another), do: false

  defp gone(%{state: state, way: way} = parcel) do
    road? = ParcelWords.on_the_road?(parcel)

    [
      refresh: road? and Couriers.follows?(parcel),
      lose: road?,
      come_back: way == :sent and state in [:on_its_way, :out, :lost, :delivered],
      ask: road? and parcel.moves == :quiet and is_nil(parcel.traced_at),
      report: way == :sent and state not in [:packed, :opened] and is_nil(parcel.reported_at),
      settle: not_counted?(parcel)
    ]
  end

  defp not_counted?(%{off_the_shelf: false, test: false, state: state}),
    do: state in [:on_its_way, :out, :delivered]

  defp not_counted?(_counted), do: false

  defp of_order(%{order_state: state}, user, letter) do
    order? = ParcelMoves.may?(user, :order)
    [mail: letter != nil and state != :ended, order: order?, cost: order?]
  end

  defp resend(%{resent_order_id: before} = parcel, user) do
    case ParcelMoves.may?(user, :order_place) and Resend.may(parcel) do
      :ok -> :yes
      {:error, _why} when before != nil -> :done
      _no -> :no
    end
  end

  defp letter(%{id: id, site_id: site_id}) do
    Letter
    |> Ash.Query.filter(
      shipment_id == ^id and email in ["shipped", "pickready"] and state != :skipped
    )
    |> Ash.Query.sort(inserted_at: :desc)
    |> Ash.Query.limit(1)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
  end
end
