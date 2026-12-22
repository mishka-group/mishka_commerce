# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Helpers do
  @moduledoc "What the parts of the offers share: the lock on a discount and the counts of telemetry."

  require Ash.Query

  alias MishkaCommerce.Offers.Discount

  @events [:mishka_cms, :commerce_offers]

  @doc "The discount as it is now, with its `state`, held until the transaction ends."
  @spec lock(String.t(), String.t()) :: {:ok, struct()} | :error
  def lock(id, site_id) do
    Discount
    |> Ash.Query.filter(id == ^id)
    |> Ash.Query.load(:state)
    |> Ash.Query.lock(:for_update)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> case do
      nil -> :error
      discount -> {:ok, discount}
    end
  end

  @doc "Counts one thing that happened, with the store and no code. The names are in `MishkaCommerce.Offers`."
  @spec count(atom(), String.t(), map(), pos_integer()) :: :ok
  def count(what, site_id, about \\ %{}, many \\ 1),
    do: :telemetry.execute(@events ++ [what], %{count: many}, Map.put(about, :site_id, site_id))
end
