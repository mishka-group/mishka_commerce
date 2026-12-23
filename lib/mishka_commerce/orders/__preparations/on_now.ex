# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Preparations.OnNow do
  @moduledoc """
  Leaves the steps orders go through now: those that are on, with the ones a new store or a plugin just switched on still had to
  get (`MishkaCommerce.Orders.Flow`).
  """

  use Ash.Resource.Preparation

  alias MishkaCommerce.Orders.Flow

  @impl true
  def prepare(query, _opts, _context) do
    query
    |> Ash.Query.before_action(&grown/1)
    |> Ash.Query.after_action(fn _query, steps -> {:ok, Enum.filter(steps, & &1.on?)} end)
  end

  defp grown(%{tenant: "" <> site_id} = query) do
    Flow.all(site_id)
    query
  end

  defp grown(query), do: query
end
