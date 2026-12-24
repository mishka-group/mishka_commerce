# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.ParcelTrack do
  @moduledoc """
  What a buyer is told of the parcels of their order, behind the link of an email (`MishkaCommerce.Mail.LinkSource`): for each one its state in words, the stops it has
  passed, what is in it, the courier with its number, and when it is meant to be there. For one they fetch it is the place, its hours and the code.

  Only words leave: no id, no address of the buyer, no cost of a label, and nothing a person of the store wrote. A parcel the store still packs is not told, as it may be opened
  again.
  """

  use GuardedStruct

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Delivery.{Follow, Shipment}
  alias MishkaCommerce.Delivery.Helpers.Parcels
  alias MishkaCommerce.Helpers.{Shapes, TimeZones}
  alias MishkaCommerce.Mail.{Letter, Words, Writer}

  @road [:packed, :on_its_way, :out, :delivered]
  @said %{
    packed: :parcel_packed,
    on_its_way: :parcel_on_its_way,
    out: :parcel_out,
    delivered: :parcel_delivered,
    back: :parcel_back,
    lost: :parcel_lost
  }

  guardedstruct do
    field :title, String.t(), doc: "Which of the parcels it is. None for an order in one."
    field :state, String.t(), enforce: true
    field :tone, atom(), default: :moving, doc: "`:moving`, `:there` or `:trouble`."
    field :expected, String.t(), doc: "The day the courier means to be there."
    field :courier, String.t()
    field :number, String.t()
    field :url, String.t(), doc: "The courier's own page of it."
    field :code, String.t(), doc: "What the buyer says to fetch it."
    field :place, String.t(), doc: "Where they fetch it."
    field :hours, String.t()

    sub_field :stops, list(struct()), structs: true, default: [] do
      field :label, String.t(), enforce: true
      field :passed, boolean(), default: false
      field :at, String.t()
      field :where, String.t()
    end

    sub_field :lines, list(struct()), structs: true, default: [] do
      field :name, String.t(), enforce: true
      field :note, String.t()
      field :quantity, String.t(), enforce: true
      field :photo, String.t()
    end
  end

  @doc "The parcels of an order in the language that is spoken, those that left and those that wait to be fetched."
  @spec of(struct()) :: [t()]
  def of(%{id: id, site_id: site_id} = order) do
    parcels = id |> Follow.parcels(site_id) |> Parcels.there()

    parcels =
      Ash.load!(parcels, [:scans], tenant: site_id, authorize?: false, domain: MishkaCommerce)

    several? = match?([_first, _second | _more], parcels) or left?(order, parcels)

    for {parcel, place} <- Enum.with_index(parcels, 1), told?(parcel) do
      parcel
      |> facts(order)
      |> Map.put(
        :title,
        if(several?, do: Words.said(:parcel_number, number: Localized.number(place)))
      )
      |> built()
    end
  end

  @doc "The last email the buyer got of this parcel, or nil."
  @spec letter(struct()) :: struct() | nil
  def letter(%{id: id, site_id: site_id}) do
    Letter
    |> Ash.Query.filter(
      shipment_id == ^id and email in ["shipped", "pickready"] and state != :skipped
    )
    |> Ash.Query.sort(inserted_at: :desc)
    |> Ash.Query.limit(1)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
  end

  @doc "One parcel nobody packed, for the preview of the page."
  @spec sample([map()]) :: [t()]
  def sample(lines) do
    now = DateTime.utc_now()
    steps = [{:packed, -2}, {:on_its_way, -1}, {:out, nil}, {:delivered, nil}]

    [
      built(%{
        state: Words.said(:parcel_on_its_way),
        expected: now |> DateTime.add(1, :day) |> Localized.date(),
        courier: "Fast Post",
        number: "FP123456",
        lines: Enum.map(lines, &Map.take(&1, [:name, :note, :quantity, :photo])),
        stops:
          for {state, days} <- steps do
            %{
              label: Words.said(@said[state]),
              passed: days != nil,
              at: days && now |> DateTime.add(days, :day) |> Localized.datetime()
            }
            |> filled()
          end
      })
    ]
  end

  defp left?(%{lines: lines}, parcels),
    do: lines |> Parcels.left(parcels) |> Enum.any?(fn {_id, units} -> units > 0 end)

  defp told?(%{way: :pickup}), do: true
  defp told?(%{state: state}), do: state != :packed

  defp facts(%{way: :pickup} = parcel, %{delivery: delivery} = order) do
    pickup = Shapes.at(delivery, :pickup)
    waits? = parcel.state == :packed

    %{
      state: Words.said(if(waits?, do: :ready, else: :parcel_fetched)),
      tone: if(waits?, do: :moving, else: :there),
      code: if(waits?, do: parcel.code),
      place: said([Shapes.at(pickup, :name), Shapes.at(pickup, :address)]),
      hours: Shapes.at(pickup, :hours),
      lines: lines(parcel, order)
    }
  end

  defp facts(%{state: state} = parcel, order) do
    %{
      state: Words.said(@said[state]),
      tone: tone(state),
      expected: state in Shipment.on_the_road() && expected(parcel),
      courier: said([parcel.carrier_name, parcel.service]),
      number: parcel.tracking_number,
      url: parcel.tracking_url,
      stops: if(state in @road, do: stops(parcel), else: []),
      lines: lines(parcel, order)
    }
  end

  defp tone(:delivered), do: :there
  defp tone(state) when state in [:lost, :back], do: :trouble
  defp tone(_moving), do: :moving

  defp expected(%{expected_at: nil}), do: nil
  defp expected(%{expected_at: at, site_id: id}), do: at |> TimeZones.at(id) |> Localized.date()

  defp stops(%{state: state} = parcel) do
    reached = Enum.find_index(@road, &(&1 == state))
    scans = Map.new(parcel.scans, &{&1.kind, &1})
    zone = TimeZones.of(parcel.site_id)

    times = %{
      packed: {parcel.packed_at, nil},
      on_its_way: {parcel.handed_at, where(scans[:picked_up])},
      out: {scans[:out] && scans[:out].at, where(scans[:out])},
      delivered: {parcel.delivered_at, nil}
    }

    for {stop, place} <- Enum.with_index(@road) do
      {at, where} = times[stop]
      passed? = place <= reached

      filled(%{
        label: Words.said(@said[stop]),
        passed: passed?,
        at: passed? && at && at |> DateTime.shift_zone!(zone) |> Localized.datetime(:yMMMdHm),
        where: passed? && where
      })
    end
  end

  defp where(nil), do: nil
  defp where(%{place: place}), do: place

  defp lines(%{lines: lines, site_id: site_id}, _order) do
    for line <- lines do
      filled(%{
        name: line.name,
        note: line.variant_name,
        quantity: Localized.number(line.quantity),
        photo: Writer.photo(line.image, site_id)
      })
    end
  end

  defp said(parts) do
    case Enum.reject(parts, &(&1 in [nil, ""])) do
      [] -> nil
      parts -> Enum.join(parts, ", ")
    end
  end

  defp filled(map), do: Map.reject(map, fn {_name, value} -> value in [nil, "", false] end)

  defp built(facts) do
    {:ok, parcel} = facts |> filled() |> builder()
    parcel
  end
end
