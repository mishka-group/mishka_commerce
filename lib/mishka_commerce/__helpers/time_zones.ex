# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.TimeZones do
  @moduledoc """
  The time zones in people's words: "Eastern Time, New York" for `America/New_York`, in the reader's
  language (Unicode CLDR, through `Localize`). A row keeps the IANA name.

  And the time zone of a store, which every day and time on a page of Commerce is told in. A moment is kept in UTC, and
  `MishkaCmsCore.Localized` writes it as it is given, so it goes through `at/2` first:

      Localized.date(TimeZones.at(discount.inserted_at, discount.site_id))

  A list loads the moments of its rows with `MishkaCommerce.Resources.Calculations.StoreTime`, in one query. "3 minutes ago"
  needs neither.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized

  @doc "The time zone of the store `site_id`."
  @spec of(String.t()) :: String.t()
  def of(site_id),
    do: MishkaCommerce.public_store_profile!(tenant: site_id, authorize?: false).time_zone

  @doc "The day it is now in the store `site_id`."
  @spec today(String.t()) :: Date.t()
  def today(site_id), do: site_id |> of() |> DateTime.now!() |> DateTime.to_date()

  @doc "The moment `at` on the clock of the store `site_id`."
  @spec at(DateTime.t(), String.t()) :: DateTime.t()
  def at(%DateTime{} = at, site_id), do: DateTime.shift_zone!(at, of(site_id))

  @doc """
  The name of `zone`: what its time is called, then its city. A zone with no city (`Etc/UTC`) is what its
  time is called. A name nobody knows is written as it is.
  """
  @spec name(String.t()) :: String.t()
  def name(zone) when is_binary(zone) do
    with {:ok, now} <- DateTime.now(zone),
         {:ok, time} <- Localize.DateTime.to_string(now, format: "vvvv") do
      time |> String.replace(~r/\s*\(.*\)\z/, "") |> with_city(now, zone)
    else
      {:error, _unknown} -> zone
    end
  end

  defp with_city(time, _now, "Etc/" <> _no_city), do: time

  defp with_city(time, now, _zone) do
    case Localize.DateTime.to_string(now, format: "VVV") do
      {:ok, city} -> time <> ", " <> city
      {:error, _none} -> time
    end
  end

  @doc """
  Every time zone as the choices of a field, `{name, zone}` by name. Made once for each language and kept,
  since a name does not change with the season.
  """
  @spec options() :: [{String.t(), String.t()}]
  def options do
    key = {__MODULE__, to_string(Localize.get_locale())}

    case :persistent_term.get(key, nil) do
      nil -> tap(made(), &:persistent_term.put(key, &1))
      options -> options
    end
  end

  @doc "The `validator:` of a field that holds one. An empty one is left to the attribute, which says it is required."
  @spec valid(atom(), String.t() | nil) ::
          {:ok, atom(), String.t() | nil} | {:error, atom(), String.t()}
  def valid(field, nil), do: {:ok, field, nil}

  def valid(field, zone) do
    case DateTime.now(zone) do
      {:ok, _now} -> {:ok, field, zone}
      {:error, _unknown} -> {:error, field, dgettext_noop("errors", "is not a time zone")}
    end
  end

  defp made do
    ["Etc/UTC" | Localize.known_timezones()]
    |> Enum.uniq()
    |> Enum.map(&{name(&1), &1})
    |> Localized.sort_by(&elem(&1, 0))
  end
end
