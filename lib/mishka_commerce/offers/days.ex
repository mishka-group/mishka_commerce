# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Days do
  @moduledoc """
  The days of a discount in its store's own time zone: it starts at midnight as its first day begins and ends at midnight
  as its last day is over, wherever the server and the seller are. The time zone is `MishkaCommerce.Helpers.TimeZones.of/1`.

  On a day the clocks go forward at midnight there is no midnight: that day begins with its first minute.
  """

  alias MishkaCommerce.Helpers.{Days, TimeZones}

  @doc "The moment `day` begins in the store."
  @spec begins(Date.t(), String.t()) :: DateTime.t()
  def begins(%Date{} = day, site_id), do: Days.begins(day, TimeZones.of(site_id))

  @doc "The moment `day` is over in the store."
  @spec over(Date.t(), String.t()) :: DateTime.t()
  def over(%Date{} = day, site_id), do: Days.over(day, TimeZones.of(site_id))
end
