# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.ParcelWords do
  @moduledoc """
  A parcel (`MishkaCommerce.Delivery.Shipment`) in words for who works on it: its pill, its way as the dark band of its page draws it
  (`MishkaCommerceWeb.Templates.Tracking`), and what was heard of it (`MishkaCommerceWeb.Templates.Stream`).
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Delivery.Shipment
  alias MishkaCommerce.Helpers.{Bidi, TimeZones}
  alias MishkaCommerceWeb.Design
  alias MishkaCommerceWeb.Parts.Catalogue.Margin
  alias MishkaCommerceWeb.Parts.Orders.OrderWords
  alias MishkaCommerceWeb.Shared.DoneBy

  @road [:packed, :on_its_way, :out, :delivered]

  @doc "The page of a parcel."
  @spec path(map() | String.t()) :: String.t()
  def path(%{id: id}), do: path(id)
  def path(id), do: "/admin/dashboard/commerce/shipments/" <> id

  @doc "How many of what: `2 × Bowl, Blue`."
  @spec piece(map()) :: String.t()
  def piece(%{quantity: quantity, name: name, variant_name: options}) do
    called = if options in [nil, ""], do: name, else: "#{name}, #{options}"
    if quantity == 1, do: called, else: "#{Localized.number(quantity)} × #{called}"
  end

  @doc "The town and the country of an address."
  @spec town(map()) :: String.t() | nil
  def town(to) do
    [to[:city], to[:country] && OrderWords.country(to.country)]
    |> Enum.reject(&(&1 in [nil, ""]))
    |> case do
      [] -> nil
      said -> Enum.join(said, ", ")
    end
  end

  @doc "How many parcels."
  @spec parcels(non_neg_integer()) :: String.t()
  def parcels(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} parcel}}\n* {{{$count} parcels}}",
      count: count
    )
  end

  @doc "What a parcel is called: that of its order, and which one when there are more."
  @spec title(struct()) :: String.t()
  def title(%{number: number, parts: parts, place: place}) when parts > 1,
    do:
      gettext("Parcel {$place} of {$parts} of {$number}",
        place: place,
        parts: parts,
        number: number
      )

  def title(%{number: number}), do: gettext("Parcel of {$number}", number: number)

  @doc "The pill of a parcel."
  @spec pill(struct()) :: Design.entry()
  def pill(%{moves: :quiet}), do: Design.pill(:bad, gettext("No scan for a while"))
  def pill(%{state: :packed, way: :pickup}), do: Design.entry(:shipment, :ready_for_pickup)
  def pill(%{state: :packed}), do: Design.entry(:shipment, :packed)
  def pill(%{state: :on_its_way}), do: Design.entry(:shipment, :on_its_way)
  def pill(%{state: :out}), do: Design.entry(:shipment, :out_for_delivery)
  def pill(%{state: :delivered}), do: Design.entry(:shipment, :delivered)
  def pill(%{state: :lost}), do: Design.pill(:bad, gettext("Lost"))
  def pill(%{state: :back}), do: Design.entry(:shipment, :sent_back)
  def pill(%{state: :opened}), do: Design.pill(:mute, gettext("Opened again"))

  @doc "The line under the title of its page: the courier, what is in it, what it weighs and the town."
  @spec about(struct()) :: String.t()
  def about(%{goes_to: to} = parcel) do
    Bidi.dotted([
      courier(parcel),
      OrderWords.items(parcel.pieces),
      parcel.weight_grams && Margin.weight(parcel.weight_grams, parcel.weight_unit),
      parcel.way == :sent && town(to) && gettext("to {$town}", town: town(to))
    ])
  end

  @doc "The courier and its service, or that the buyer fetches it."
  @spec courier(struct()) :: String.t()
  def courier(%{way: :pickup}), do: gettext("Picked up at the shop")
  def courier(%{carrier_name: nil, service: nil}), do: gettext("No courier yet")

  def courier(%{carrier_name: name, service: service}),
    do: [name, service] |> Enum.reject(&(&1 in [nil, ""])) |> Enum.join(", ")

  ## The dark band

  @doc "The way of a parcel, for the band over its page."
  @spec way(struct(), map()) :: map()
  def way(%{way: :pickup, state: state} = parcel, _state) do
    there? = state == :delivered
    zone = TimeZones.of(parcel.site_id)

    %{
      caption: if(there?, do: gettext("Handed over"), else: gettext("Waits at the shop")),
      value: if(there?, do: moment(parcel.delivered_at, zone), else: gettext("For its buyer")),
      note: gettext("The buyer shows the code in their email."),
      stops: [
        %{label: gettext("Packed"), at: moment(parcel.packed_at, zone), state: :done},
        %{
          label: gettext("Handed over"),
          at: moment(parcel.delivered_at, zone),
          state: if(there?, do: :done, else: :later)
        }
      ]
    }
  end

  def way(%{state: state} = parcel, _state) do
    zone = TimeZones.of(parcel.site_id)
    {caption, value} = arrives(parcel, zone)

    %{
      caption: caption,
      value: value,
      note: courier(parcel),
      side: parcel.seen_at && gettext("Last heard {$ago}", ago: Localized.ago(parcel.seen_at)),
      stops: stops(parcel, state, zone)
    }
  end

  defp arrives(%{state: :delivered, delivered_at: at}, zone),
    do: {gettext("Arrived"), moment(at, zone)}

  defp arrives(%{state: :packed}, _zone), do: {gettext("Waits here"), gettext("For the courier")}

  defp arrives(%{state: :lost}, _zone),
    do: {gettext("Lost"), gettext("The courier cannot find it")}

  defp arrives(%{state: :back}, _zone),
    do: {gettext("Came back"), gettext("It is with you again")}

  defp arrives(%{state: :opened}, _zone), do: {gettext("Opened"), gettext("It was never sent")}

  defp arrives(%{expected_at: nil, handed_at: at}, _zone),
    do: {gettext("On its way"), gettext("Left {$ago}", ago: Localized.ago(at))}

  defp arrives(%{expected_at: at}, zone) do
    day = at |> DateTime.shift_zone!(zone) |> Localized.date()

    if DateTime.before?(at, DateTime.utc_now()),
      do: {gettext("Should be there"), day},
      else: {gettext("Arrives"), day}
  end

  defp stops(parcel, state, zone) do
    ended? = state in [:lost, :back, :opened]
    here = Enum.find_index(@road, &(&1 == state)) || if(parcel.handed_at, do: 1, else: 0)
    scans = Map.new(parcel.scans, &{&1.kind, &1})

    times = %{
      packed: parcel.packed_at,
      on_its_way: parcel.handed_at,
      out: scans[:out] && scans[:out].at,
      delivered: parcel.delivered_at
    }

    for {stop, place} <- Enum.with_index(@road) do
      %{
        label: stop(stop),
        note: with(%{place: place} <- scans[heard(stop)], do: place),
        at: if(place <= here, do: moment(times[stop], zone)),
        state: stands(place, here, state, ended?)
      }
    end
  end

  defp stands(place, here, _state, true) when place == here, do: :bad
  defp stands(place, here, :delivered, _ended?) when place == here, do: :done
  defp stands(place, here, _state, _ended?) when place == here, do: :now
  defp stands(place, here, _state, _ended?) when place < here, do: :done
  defp stands(_place, _here, _state, _ended?), do: :later

  defp heard(:on_its_way), do: :picked_up
  defp heard(stop), do: stop

  defp stop(:packed), do: gettext("Packed")
  defp stop(:on_its_way), do: gettext("With the courier")
  defp stop(:out), do: gettext("Out for delivery")
  defp stop(:delivered), do: gettext("Delivered")

  defp moment(nil, _zone), do: nil
  defp moment(at, zone), do: at |> DateTime.shift_zone!(zone) |> Localized.datetime(:yMMMdHm)

  ## What was heard of it

  @doc "One thing that was heard of a parcel, for the list on its page."
  @spec scan(struct(), map()) :: map()
  def scan(%{kind: kind, place: place, words: words, at: at, by: by} = event, _state) do
    {title, icon, tone} = heard_as(kind)

    %{
      title: title,
      icon: icon,
      tone: tone,
      note:
        Bidi.dotted([
          place,
          words,
          if(by == :courier, do: gettext("the courier said so"), else: DoneBy.by(event.done_by))
        ]),
      at: Localized.ago(at)
    }
  end

  defp heard_as(:label), do: {gettext("The label was made"), "tag", :info}
  defp heard_as(:packed), do: {gettext("Packed"), "box", :info}
  defp heard_as(:opened), do: {gettext("Opened again"), "undo", :mute}
  defp heard_as(:picked_up), do: {gettext("The courier has it"), "truck", :info}
  defp heard_as(:taken_back), do: {gettext("It did not leave after all"), "undo", :mute}
  defp heard_as(:moving), do: {gettext("On its way"), "truck", :info}
  defp heard_as(:out), do: {gettext("Out for delivery"), "truck", :info}
  defp heard_as(:missed), do: {gettext("Nobody was home"), "warn", :warn}
  defp heard_as(:delivered), do: {gettext("Delivered"), "check", :ok}
  defp heard_as(:given), do: {gettext("Handed over at the shop"), "check", :ok}
  defp heard_as(:not_arrived), do: {gettext("It did not arrive after all"), "undo", :mute}
  defp heard_as(:back), do: {gettext("Came back"), "undo", :warn}
  defp heard_as(:lost), do: {gettext("Lost"), "warn", :bad}
  defp heard_as(:asked), do: {gettext("The courier was asked where it is"), "search", :info}
  defp heard_as(:reported), do: {gettext("The courier was told what went wrong"), "warn", :warn}
  defp heard_as(:note), do: {gettext("The courier wrote"), "mail", :mute}

  @doc "What the counter does first when a parcel is fetched, by how the money of its order stands. It names no amount, for who only packs."
  @spec at_the_counter(atom() | nil) :: String.t()
  def at_the_counter(:on_delivery),
    do: gettext("Take the money first: this order is paid at the counter. Then ask for the code.")

  def at_the_counter(_paid), do: gettext("Ask the buyer for the code in their email.")

  @doc "What the page says once `given` (`MishkaCommerce.Delivery.FetchForm`) handed a parcel over."
  @spec handed(struct()) :: {atom(), String.t()}
  def handed(%{said: "" <> trouble}),
    do: {:warn, gettext("The buyer has it, but the money is not written down.") <> " " <> trouble}

  def handed(%{money: :have}),
    do: {:ok, gettext("Handed over to the buyer. The order is paid.")}

  def handed(%{money: :later}),
    do: {:warn, gettext("Handed over to the buyer. The order is still to be paid.")}

  def handed(_paid), do: {:ok, gettext("Handed over to the buyer.")}

  @doc "Whether the parcel is on the road."
  @spec on_the_road?(struct()) :: boolean()
  def on_the_road?(%{state: state}), do: state in Shipment.on_the_road()
end
