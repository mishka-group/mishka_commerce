# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Helpers.Days do
  @moduledoc "When a day began in a store, by the clock of the store, for the lists that ask for today or the last days."

  alias MishkaCommerce.Store.StoreProfile

  @every_store %{shared: %{private: %{multitenancy: :bypass_all}}}

  @doc "When the day `back` days ago began, for the store `site_id`, or for every store when there is none."
  @spec starts(String.t() | nil, non_neg_integer()) :: [{String.t(), DateTime.t()}]
  def starts(site_id, back \\ 0) do
    for %{site_id: site_id, time_zone: zone} <- profiles(site_id),
        do: {site_id, start(zone, back)}
  end

  defp profiles(nil) do
    StoreProfile
    |> Ash.Query.set_context(@every_store)
    |> Ash.Query.select([:site_id, :time_zone])
    |> Ash.read!(authorize?: false)
  end

  defp profiles(site_id) do
    StoreProfile
    |> Ash.Query.select([:site_id, :time_zone])
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  defp start(zone, back) do
    day = zone |> DateTime.now!() |> DateTime.to_date() |> Date.add(-back)

    case DateTime.new(day, ~T[00:00:00], zone) do
      {:ok, at} -> at
      {:ambiguous, first, _second} -> first
      {:gap, _before, just_after} -> just_after
    end
    |> DateTime.shift_zone!("Etc/UTC")
  end
end
