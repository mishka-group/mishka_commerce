# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Days do
  @moduledoc """
  The days of a discount in its store's own time zone: it starts at midnight as its first day begins and ends at midnight
  as its last day is over, wherever the server and the seller are.
  """

  @doc "The day it is now in the store `site_id`."
  @spec today(String.t()) :: Date.t()
  def today(site_id), do: site_id |> zone() |> DateTime.now!() |> DateTime.to_date()

  @doc "The moment `day` begins in the store."
  @spec begins(Date.t(), String.t()) :: DateTime.t()
  def begins(%Date{} = day, site_id), do: midnight(day, zone(site_id))

  @doc "The moment `day` is over in the store."
  @spec over(Date.t(), String.t()) :: DateTime.t()
  def over(%Date{} = day, site_id), do: day |> Date.add(1) |> begins(site_id)

  # On a day the clocks go forward at midnight there is no midnight: the day begins with its first minute.
  defp midnight(day, zone) do
    case DateTime.new(day, ~T[00:00:00.000000], zone) do
      {:ok, at} -> at
      {:ambiguous, first, _second} -> first
      {:gap, _before, just_after} -> just_after
    end
    |> DateTime.shift_zone!("Etc/UTC")
  end

  defp zone(site_id),
    do: MishkaCommerce.public_store_profile!(tenant: site_id, authorize?: false).time_zone
end
