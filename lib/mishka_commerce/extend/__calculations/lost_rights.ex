# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Calculations.LostRights do
  @moduledoc """
  The rights of a `MishkaCommerce.Extend.ApiKey` that open nothing now, since the person who made it does not hold them any more: all
  of them when that person is gone. The people are read as the system, in one query for a whole list, and never leave this module.
  """

  use Ash.Resource.Calculation

  alias MishkaCommerce.Extend.Rights

  @impl true
  def load(_query, _opts, _context), do: [:rights, :made_by_id, :site_id]

  @impl true
  def calculate(keys, _opts, _context) do
    makers = keys |> Enum.map(& &1.made_by_id) |> Rights.people()
    Enum.map(keys, &(&1.rights -- Rights.held(makers[&1.made_by_id], &1.site_id)))
  end
end
