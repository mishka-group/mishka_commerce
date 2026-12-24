# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.LaneRow do
  @moduledoc """
  The cells of an order on the page Fulfilment (`MishkaCommerce.Delivery.ToSend`), and the one thing to do with it next. They read what the row has and ask nothing. No price
  is on them.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Delivery.Shipment
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerce.Orders.Flow
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Catalogue.Margin
  alias MishkaCommerceWeb.Parts.Delivery.ParcelWords
  alias MishkaCommerceWeb.Parts.Orders.OrderWords

  @shown 3

  @doc "Its number, and how long it is paid, in red when somebody should have packed it by now."
  @spec number(map()) :: Phoenix.LiveView.Rendered.t()
  def number(%{paid_at: paid_at, placed_at: placed_at} = order) do
    {late, words} = OrderWords.age(order)

    assigns = %{
      __changed__: nil,
      number: order.number,
      pickup?: order.picked_up,
      first?: order.pack_first and order.stage == :paid,
      late?: late == :late,
      age:
        words ||
          if(paid_at,
            do: gettext("paid {$ago}", ago: Localized.ago(paid_at)),
            else: Localized.ago(placed_at)
          )
    }

    ~H"""
    <span class="flex min-w-0 items-center gap-1.5">
      <span class={["truncate text-[12.5px] font-bold text-[#17161a]", Components.mono_font()]}>
        <bdi>{@number}</bdi>
      </span>
      <span :if={@first?} title={gettext("Pack it first")} class="inline-flex text-[#a23a52]">
        <Components.glyph name="bolt" size={13} />
        <span class="sr-only">{gettext("Pack it first")}</span>
      </span>
      <span :if={@pickup?} title={gettext("The buyer picks it up")} class="inline-flex text-[#4f4bcc]">
        <Components.glyph name="store" size={13} />
        <span class="sr-only">{gettext("The buyer picks it up")}</span>
      </span>
    </span>
    <span class={[
      "block truncate text-[11px]",
      (@late? && "font-bold text-[#a23a52]") || "font-medium text-[#6f6d68]"
    ]}>
      {@age}
    </span>
    """
  end

  defp first([piece | _more]), do: ParcelWords.piece(piece)
  defp first([]), do: gettext("Nothing to send")

  @doc "The first pictures and the first piece of it, and how many there are."
  @spec pieces(map()) :: Phoenix.LiveView.Rendered.t()
  def pieces(%{to_pack: %{pieces: pieces}}) do
    assigns = %{
      __changed__: nil,
      pictures: Enum.take(pieces, @shown),
      first: first(pieces),
      more: max(length(pieces) - 1, 0),
      count: OrderWords.items(Enum.sum_by(pieces, & &1.quantity))
    }

    ~H"""
    <span class="flex min-w-0 items-center gap-2.5">
      <span class="flex flex-none -space-x-2.5 rtl:space-x-reverse" aria-hidden="true">
        <Components.swatch
          :for={piece <- @pictures}
          look={piece.look}
          size={34}
          class="ring-2 ring-white"
        />
      </span>
      <span class="min-w-0">
        <span class="block truncate text-[12.5px] font-semibold text-[#17161a]">
          <bdi>{@first}</bdi>
          <span :if={@more > 0} class="font-bold text-[#6f6d68]">
            {gettext("+{$count} more", count: @more)}
          </span>
        </span>
        <span class="block truncate text-[11px] font-medium text-[#6f6d68]">{@count}</span>
      </span>
    </span>
    """
  end

  @doc "Whom it is for, and the town, or where they fetch it."
  @spec buyer(map()) :: Phoenix.LiveView.Rendered.t()
  def buyer(%{to_pack: %{to: to, pickup: pickup}}) do
    assigns = %{
      __changed__: nil,
      name: to[:name] || gettext("No name"),
      place:
        if(pickup,
          do: gettext("Picks it up: {$place}", place: pickup),
          else: ParcelWords.town(to)
        )
    }

    ~H"""
    <span class="block truncate text-[12.5px] font-semibold text-[#17161a]"><bdi>{@name}</bdi></span>
    <span :if={@place} class="block truncate text-[11px] font-medium text-[#6f6d68]">
      <bdi>{@place}</bdi>
    </span>
    """
  end

  @doc "How it is sent, and how far its parcels are. One on hold says why."
  @spec parcel(map()) :: Phoenix.LiveView.Rendered.t()
  def parcel(%{payment_state: :refunded, stage: stage}) when stage in [:paid, :packed],
    do: stopped(gettext("All its money went back to the buyer, so nothing of it is to be sent."))

  def parcel(%{state: :on_hold, held_for: held_for, hold_reason: reason}),
    do: stopped(reason || held(held_for))

  def parcel(%{parcels: parcels, to_pack: %{way: way, left: left}} = order) do
    assigns = %{
      __changed__: nil,
      way: way || gettext("No delivery chosen"),
      note: note(parcels, left, order.weight_unit),
      late?: Enum.any?(parcels, &(&1.moves == :quiet))
    }

    ~H"""
    <span class="block truncate text-[12.5px] font-semibold text-[#17161a]"><bdi>{@way}</bdi></span>
    <span class={[
      "block truncate text-[11px] font-medium",
      (@late? && "font-bold text-[#a23a52]") || "text-[#6f6d68]"
    ]}>
      {@note}
    </span>
    """
  end

  defp note([], _left, _unit), do: gettext("not packed yet")

  defp note([parcel], 0, unit) do
    cond do
      parcel.moves == :quiet ->
        gettext("no news for a while")

      parcel.weight_grams ->
        Bidi.dotted([Margin.weight(parcel.weight_grams, unit), label(parcel)])

      true ->
        label(parcel)
    end
  end

  defp note(parcels, 0, _unit) do
    if Enum.any?(parcels, &(&1.moves == :quiet)),
      do: gettext("no news of one for a while"),
      else: ParcelWords.parcels(length(parcels))
  end

  defp note(parcels, left, _unit) do
    Bidi.dotted([
      gettext("{$parcels} packed", parcels: ParcelWords.parcels(length(parcels))),
      gettext("{$items} left", items: OrderWords.items(left))
    ])
  end

  defp label(%{state: :packed, way: :pickup}), do: gettext("ready to fetch")
  defp label(%{label_trouble: "" <> _why}), do: gettext("the label was not bought")
  defp label(%{label_wanted_at: %DateTime{}}), do: gettext("the label is being bought")
  defp label(%{tracking_number: "" <> number}), do: number
  defp label(_none), do: gettext("no tracking number")

  defp held(:risk), do: gettext("The payment looks risky. Somebody has to look at it first.")
  defp held(_a_person), do: gettext("Somebody holds it.")

  defp stopped(why) do
    assigns = %{__changed__: nil, why: why}

    ~H"""
    <span class="block text-[11.5px] font-semibold text-[#a23a52] [overflow-wrap:anywhere]">
      <bdi>{@why}</bdi>
    </span>
    """
  end

  @doc "The one thing to do with the order next, for its button."
  @spec next(map()) :: map() | nil
  def next(%{state: state}) when state in [:on_hold, :ended, :done], do: nil
  def next(%{payment_state: :refunded, stage: stage}) when stage in [:paid, :packed], do: nil

  def next(%{stage: :paid, id: id, site_id: site_id, step_key: at} = order) do
    case site_id |> Flow.steps() |> Enum.drop_while(&(&1.key != at)) |> Enum.at(1) do
      %{kind: kind, key: key, label: label} when kind != :core ->
        %{id: id, step: key, label: label}

      _packing ->
        if order.to_pack.left > 0, do: %{id: id, step: "pack", label: gettext("Pack")}
    end
  end

  def next(%{stage: :packed, parcels: parcels, id: id}) do
    case Enum.filter(parcels, &(&1.state == :packed)) do
      [%{way: :pickup, id: parcel} | _more] ->
        %{id: id, parcel: parcel, step: "give", label: gettext("Hand it over")}

      [_one | _more] ->
        %{id: id, step: "hand_over", label: gettext("Handed over")}

      [] ->
        nil
    end
  end

  def next(%{stage: :shipped, parcels: parcels, id: id}) do
    if Enum.any?(parcels, &(&1.state in Shipment.on_the_road())),
      do: %{id: id, step: "arrive", label: gettext("Delivered")}
  end

  def next(_order), do: nil

  @doc "Where a press on the row leads: its parcel, or nowhere while there is none."
  @spec path(map()) :: String.t() | nil
  def path(%{parcels: [_first | _more] = parcels}),
    do: parcels |> List.last() |> ParcelWords.path()

  def path(_not_packed), do: nil

  @doc "What a row is read out as."
  @spec name(map()) :: String.t()
  def name(%{number: number}), do: gettext("Order {$number}", number: number)
end
