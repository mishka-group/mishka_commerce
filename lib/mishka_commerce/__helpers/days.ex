# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.Days do
  @moduledoc """
  When a day begins by the clock of a time zone, as a moment in UTC, and what that clock shows at a moment. The zone of a store is
  `MishkaCommerce.Helpers.TimeZones.of/1`.

  On a day the clocks go forward at midnight there is no midnight: that day begins with its first minute.
  """

  @doc "The moment `day` begins in `zone`."
  @spec begins(Date.t(), String.t()) :: DateTime.t()
  def begins(%Date{} = day, zone) do
    case DateTime.new(day, ~T[00:00:00.000000], zone) do
      {:ok, at} -> at
      {:ambiguous, first, _second} -> first
      {:gap, _before, just_after} -> just_after
    end
    |> DateTime.shift_zone!("Etc/UTC")
  end

  @doc "The moment `day` is over in `zone`."
  @spec over(Date.t(), String.t()) :: DateTime.t()
  def over(%Date{} = day, zone), do: day |> Date.add(1) |> begins(zone)

  @doc "The day `at` is on in `zone`."
  @spec day(DateTime.t(), String.t()) :: Date.t()
  def day(%DateTime{} = at, zone), do: at |> DateTime.shift_zone!(zone) |> DateTime.to_date()

  @doc "The day and the hour the calendar and the clock of `zone` show at `at`."
  @spec shown(DateTime.t(), String.t()) :: {Date.t(), 0..23}
  def shown(%DateTime{} = at, zone) do
    there = DateTime.shift_zone!(at, zone)
    {DateTime.to_date(there), there.hour}
  end
end
