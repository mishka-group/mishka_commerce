# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Calculations.DoneBy do
  @moduledoc """
  What the person of the staff in the attribute `of` is called (`MishkaCommerce.Helpers.Person`), or nil:

      calculate :done_by, :string, {DoneBy, of: :actor_id}
  """

  use Ash.Resource.Calculation

  alias MishkaCommerce.Helpers.Person

  @impl true
  def load(_query, opts, _context), do: [opts[:of]]

  @impl true
  def calculate(rows, opts, _context) do
    ids = Enum.map(rows, &Map.get(&1, opts[:of]))
    called = Person.called_by_id(ids)
    Enum.map(ids, &called[&1])
  end
end
