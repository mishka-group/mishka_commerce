# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Places do
  @moduledoc """
  The countries of the zones, and the only writer of `MishkaCommerce.Delivery.ZoneCountry`. Every function runs inside
  the action of the zone, so a zone and its countries are saved together or not at all.

  The zones it touches are locked first, before the action writes the zone and after the event log of the store
  (`MishkaCommerce.Resources.Helpers.EventLock`), in the order of their ids. So two people who move two countries wait for each
  other instead of leaving a zone with none, and a country that somebody took meanwhile is refused with the name of the
  zone it is in. What slips past the look is refused by the database.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerce.Countries
  alias MishkaCommerce.Delivery.{ShippingZone, ZoneCountry}
  alias MishkaCommerce.Resources.Helpers.EventLock

  @rest "*"

  @doc "The code that stands for every country that is in no zone."
  @spec rest() :: String.t()
  def rest, do: @rest

  @doc "Gives a new zone its countries."
  @spec put(ShippingZone.t(), [String.t()]) :: :ok | {:error, Exception.t()}
  def put(%{site_id: site_id} = zone, codes) do
    codes = codes |> Enum.map(&String.upcase/1) |> Enum.uniq() |> Enum.sort()

    with :ok <- known(codes),
         :ok <- free(codes, site_id),
         do: each(codes, &add(zone, &1))
  end

  @doc "Takes a country in, out of the zone it is in now."
  @spec take_in(ShippingZone.t(), String.t()) :: :ok | {:error, Exception.t()}
  def take_in(%{id: id, site_id: site_id} = zone, code) do
    code = String.upcase(code)
    seen = holder(code, site_id)
    zones = lock([id | List.wrap(seen && seen.zone_id)], site_id)
    held = holder(code, site_id)
    here? = Enum.any?(zones, &(&1.id == id and is_nil(&1.removed_at)))

    with :ok <- known([code]) do
      if here? and zone_of(held) == zone_of(seen),
        do: moved(held, zone, code),
        else: {:error, moved_meanwhile()}
    end
  end

  defp moved(nil, zone, code), do: add(zone, code)
  defp moved(%{zone_id: id}, %{id: id}, _code), do: :ok

  defp moved(held, %{id: id, site_id: site_id}, _code) do
    if only?(held),
      do: {:error, only_one(held, :take_in)},
      else: done(Ash.update(held, %{zone_id: id}, scope(site_id, :system_move)))
  end

  @doc "Lets a country go. It is in no zone then."
  @spec let_out(ShippingZone.t(), String.t()) :: :ok | {:error, Exception.t()}
  def let_out(%{id: id, site_id: site_id}, code) do
    lock([id], site_id)

    case holder(String.upcase(code), site_id) do
      %{zone_id: ^id} = held ->
        if only?(held),
          do: {:error, only_one(held, :let_out)},
          else: done(Ash.destroy(held, scope(site_id, :system_drop)))

      _in_no_zone_or_another ->
        :ok
    end
  end

  @doc "Gives the countries of a zone up, as it is deleted."
  @spec give_up(ShippingZone.t()) :: :ok | {:error, Exception.t()}
  def give_up(%{id: id, site_id: site_id}) do
    lock([id], site_id)

    ZoneCountry
    |> Ash.Query.filter(zone_id == ^id and live)
    |> read(site_id)
    |> each(&live(&1, false))
  end

  @doc """
  Takes the countries of a deleted zone back, and answers those that stayed where somebody put them meanwhile, which are the
  zone's no more. A zone that would come back with none does not come back.
  """
  @spec take_back(ShippingZone.t()) :: {:ok, [String.t()]} | {:error, Exception.t()}
  def take_back(%{id: id, site_id: site_id}) do
    lock([id], site_id)
    rows = ZoneCountry |> Ash.Query.filter(zone_id == ^id and not live) |> read(site_id)
    elsewhere = rows |> Enum.map(& &1.country) |> held(site_id)

    case Enum.split_with(rows, &is_map_key(elsewhere, &1.country)) do
      {[%{country: code} | _], []} ->
        {:error, taken(code, elsewhere[code])}

      {stay, back} ->
        with :ok <- each(back, &live(&1, true)),
             :ok <- each(stay, &done(Ash.destroy(&1, scope(site_id, :system_drop)))),
             do: {:ok, Enum.map(stay, & &1.country)}
    end
  end

  defp live(%{site_id: site_id} = row, live?),
    do: done(Ash.update(row, %{live: live?}, scope(site_id, :system_live)))

  defp each(items, fun) do
    Enum.reduce_while(items, :ok, fn item, :ok ->
      case fun.(item) do
        :ok -> {:cont, :ok}
        refused -> {:halt, refused}
      end
    end)
  end

  defp add(%{id: id, site_id: site_id}, code) do
    done(Ash.create(ZoneCountry, %{zone_id: id, country: code}, scope(site_id, :system_add)))
  end

  defp known(codes) do
    case Enum.find(codes, &(&1 != @rest and &1 not in Countries.codes())) do
      nil -> :ok
      _unknown -> {:error, wrong(dgettext_noop("errors", "This is no country we know."))}
    end
  end

  defp free(codes, site_id) do
    case codes |> held(site_id) |> Enum.min(fn -> nil end) do
      nil -> :ok
      {code, name} -> {:error, taken(code, name)}
    end
  end

  defp held(codes, site_id) do
    ZoneCountry
    |> Ash.Query.filter(live and country in ^codes)
    |> Ash.Query.load(:zone)
    |> read(site_id)
    |> Map.new(&{&1.country, &1.zone.name})
  end

  defp holder(code, site_id) do
    ZoneCountry
    |> Ash.Query.filter(live and country == ^code)
    |> Ash.Query.load(:zone)
    |> read(site_id)
    |> List.first()
  end

  defp lock(ids, site_id) do
    :ok = EventLock.wait(ShippingZone, site_id)

    ShippingZone
    |> Ash.Query.filter(id in ^ids)
    |> Ash.Query.sort(:id)
    |> Ash.Query.lock(:for_update)
    |> read(site_id)
  end

  defp only?(%{zone_id: zone_id, site_id: site_id}) do
    ZoneCountry
    |> Ash.Query.filter(zone_id == ^zone_id and live)
    |> Ash.count!(tenant: site_id, authorize?: false) == 1
  end

  defp zone_of(nil), do: nil
  defp zone_of(%{zone_id: id}), do: id

  defp read(query, site_id), do: Ash.read!(query, tenant: site_id, authorize?: false)

  defp scope(site_id, action), do: [action: action, tenant: site_id, authorize?: false]

  defp done(:ok), do: :ok
  defp done({:ok, _row}), do: :ok
  defp done({:error, _error}), do: {:error, moved_meanwhile()}

  defp only_one(held, :let_out) do
    wrong(
      dgettext_noop(
        "errors",
        "%{country} is the only country of %{zone}, and a zone needs at least one. To stop delivering there, pause or delete the zone."
      ),
      names(held)
    )
  end

  defp only_one(held, :take_in) do
    wrong(
      dgettext_noop(
        "errors",
        "%{country} is the only country of %{zone}, and a zone needs at least one. To move it here, delete %{zone} on its own page first."
      ),
      names(held)
    )
  end

  defp taken(code, name) do
    wrong(
      dgettext_noop(
        "errors",
        "%{country} is in the zone %{zone} already. Move it on the page of a zone."
      ),
      country: Countries.name(code),
      zone: name
    )
  end

  defp moved_meanwhile do
    wrong(dgettext_noop("errors", "Somebody changed the zones meanwhile. Look again."))
  end

  defp names(%{country: code, zone: %{name: name}}),
    do: [country: Countries.name(code), zone: name]

  defp wrong(message, vars \\ []),
    do: InvalidAttribute.exception(field: :countries, message: message, vars: vars)
end
