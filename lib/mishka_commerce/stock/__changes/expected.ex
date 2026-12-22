# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Changes.Expected do
  @moduledoc """
  The day a batch arrives, on the calendar of its store, from `arrives_in`, the days a person typed, when no day is
  given: seven when they typed none.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Helpers.TimeZones

  @impl true
  def change(%{tenant: nil} = changeset, _opts, _context), do: changeset

  def change(%{tenant: site_id} = changeset, _opts, _context) do
    case Changeset.get_attribute(changeset, :expected_on) do
      nil ->
        days = Changeset.get_argument(changeset, :arrives_in) || 7
        day = site_id |> TimeZones.today() |> Date.add(days)
        Changeset.force_change_attribute(changeset, :expected_on, day)

      _day ->
        changeset
    end
  end
end
