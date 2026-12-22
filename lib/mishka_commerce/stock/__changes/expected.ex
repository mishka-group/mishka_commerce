# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Changes.Expected do
  @moduledoc """
  The day a batch arrives, from `arrives_in`, the days a person typed, when no day is given: seven when they
  typed none.
  """

  use Ash.Resource.Change

  alias Ash.Changeset

  @impl true
  def change(changeset, _opts, _context) do
    case Changeset.get_attribute(changeset, :expected_on) do
      nil ->
        days = Changeset.get_argument(changeset, :arrives_in) || 7

        Changeset.force_change_attribute(
          changeset,
          :expected_on,
          Date.add(Date.utc_today(), days)
        )

      _day ->
        changeset
    end
  end
end
