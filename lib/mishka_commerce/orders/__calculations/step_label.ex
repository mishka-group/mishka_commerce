# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Calculations.StepLabel do
  @moduledoc """
  What the store calls the step (`MishkaCommerce.Orders.FlowStep`) an order stands on, or a line of its history is about, in one
  read for a whole list. Who may read the order reads it, whether or not they may open the flow. A step that is gone says its key.
  """

  use Ash.Resource.Calculation

  alias MishkaCommerce.Orders.Flow

  @impl true
  def load(_query, _opts, _context), do: [:step_key, :site_id]

  @impl true
  def calculate(rows, _opts, _context) do
    names =
      rows
      |> Enum.map(& &1.site_id)
      |> Enum.uniq()
      |> Map.new(&{&1, names(&1)})

    Enum.map(rows, &(names[&1.site_id][&1.step_key] || &1.step_key))
  end

  defp names(site_id), do: site_id |> Flow.all() |> Map.new(&{&1.key, &1.label})
end
