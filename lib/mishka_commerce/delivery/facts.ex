# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Facts do
  @moduledoc """
  What the store has set up for a delivery to one country, read in a fixed number of queries as the system: a buyer who
  asks for a price may read none of these rows.
  """

  use GuardedStruct

  require Ash.Query

  alias MishkaCommerce.Delivery

  alias MishkaCommerce.Delivery.{
    Box,
    LocalDelivery,
    PickupPoint,
    Places,
    Request,
    ShippingRate,
    ShippingZone,
    ZoneCountry
  }

  guardedstruct do
    field :home, String.t(), doc: "The country of the store."
    field :ship_from, map(), doc: "The store's name, address, country and phone."
    field :far, atom(), default: :km, doc: "The unit of a distance, `:km` or `:miles`."
    field :currency, String.t(), enforce: true
    field :country, String.t(), doc: "Where it goes: the request's, or home."
    field :zone, struct(), doc: "With its rates on offer, nil for a country in no zone."
    field :pickup, [struct()], default: []
    field :local, struct(), doc: "The store's own delivery, when it is on offer."
    field :box, struct(), doc: "The usual box, if there is one."
  end

  @doc "The facts for a request, nil for a site that is no store."
  @spec of(Request.t()) :: t() | nil
  def of(%Request{site_id: site_id} = request) do
    case MishkaCommerce.store_profile(
           tenant: site_id,
           authorize?: false,
           not_found_error?: false
         ) do
      {:ok, %{home_country: home, currency: currency} = profile} ->
        country = request.country || home
        home? = is_binary(home) and country == home

        {:ok, facts} =
          builder(%{
            home: home,
            ship_from: sender(profile),
            far: if(profile.weight_unit == :imperial, do: :miles, else: :km),
            currency: currency,
            country: country,
            zone: zone(country, site_id),
            pickup: if(home?, do: pickup(site_id), else: []),
            local: if(home?, do: local(site_id)),
            box: box(site_id)
          })

        facts

      _no_store ->
        nil
    end
  end

  @doc "Where the parcels of the store come from, as a courier is told."
  @spec sender(struct()) :: map()
  def sender(%{legal_name: name, address: address, home_country: home, phone: phone}),
    do: %{name: name, address: address, country: home, phone: phone}

  @doc "The zone a country is in, with its rates on offer: its own, or the one of every other country."
  @spec zone(String.t() | nil, String.t()) :: ShippingZone.t() | nil
  def zone(nil, _site_id), do: nil

  def zone(country, site_id) do
    rest = Places.rest()

    ZoneCountry
    |> Ash.Query.filter(live and country in ^[country, rest])
    |> Ash.Query.load(zone: [rates: Ash.Query.filter(ShippingRate, offered)])
    |> read(site_id)
    |> Enum.min_by(&(&1.country == rest), fn -> %{zone: nil} end)
    |> Map.fetch!(:zone)
  end

  defp pickup(site_id) do
    if Delivery.on?(:pickup, site_id) do
      PickupPoint
      |> Ash.Query.filter(is_nil(removed_at))
      |> Ash.Query.sort(:id)
      |> read(site_id)
    else
      []
    end
  end

  defp local(site_id),
    do: LocalDelivery |> Ash.Query.filter(offered) |> read(site_id) |> List.first()

  defp box(site_id) do
    Box |> Ash.Query.filter(usual and is_nil(removed_at)) |> read(site_id) |> List.first()
  end

  defp read(query, site_id), do: Ash.read!(query, tenant: site_id, authorize?: false)
end
