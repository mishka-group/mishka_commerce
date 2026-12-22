# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Helpers do
  @moduledoc "What the parts of the offers share: the counts of telemetry."

  @events [:mishka_cms, :commerce_offers]

  @doc "Counts one thing that happened, with the store and no code. The names are in `MishkaCommerce.Offers`."
  @spec count(atom(), String.t(), map(), pos_integer()) :: :ok
  def count(what, site_id, about \\ %{}, many \\ 1),
    do: :telemetry.execute(@events ++ [what], %{count: many}, Map.put(about, :site_id, site_id))
end
