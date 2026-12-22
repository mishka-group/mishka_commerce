# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Figures do
  @moduledoc """
  The numbers above the Stock page, counted by the database for the store of the reader, or for every store when a
  master looks at all of them.
  """

  import Ecto.Query, only: [from: 2]

  require Ash.Query

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Money
  alias MishkaCommerce.Stock.{Batch, BatchLine, Shelf, StockLevel}
  alias MishkaCommerce.Store.Helpers.Rates
  alias MishkaCommerce.Store.StoreProfile

  @repo Application.compile_env!(:mishka_cms_core, :repo)
  @catalogue ["admin:dashboard:commerce:catalogue"]
  @shared "USD"

  @typedoc "`worth` is nothing for somebody who may not read what a variant costs."
  @type t :: %{
          variants: non_neg_integer(),
          to_sell: non_neg_integer(),
          held: non_neg_integer(),
          sold_out: non_neg_integer(),
          low: non_neg_integer(),
          sets: non_neg_integer(),
          coming: non_neg_integer(),
          batches: non_neg_integer(),
          next_on: Date.t() | nil,
          worth: worth() | nil
        }

  @typedoc "What the units cost, and how many stores are not in the sum, as they have no rate to USD."
  @type worth :: %{money: Money.t(), without_rate: non_neg_integer()}

  @doc "The numbers `user` may read."
  @spec of(map()) :: t()
  def of(user), do: user |> shelves() |> Map.merge(batches(user)) |> Map.put(:worth, worth(user))

  # A set has no units of its own, and only what is on the site is sold out or low.
  defp shelves(%{site_id: site_id} = user) do
    action = if site_id, do: :list, else: :master_list
    live = &Ash.Query.filter(Shelf, live and state == ^&1)

    Shelf
    |> Ash.Query.for_read(action, %{}, actor: user, tenant: site_id)
    |> Ash.aggregate!([
      {:variants, :count},
      {:sets, :count, query: Ash.Query.filter(Shelf, is_set)},
      {:to_sell, :sum, field: :to_sell, default: 0, query: Ash.Query.filter(Shelf, not is_set)},
      {:held, :sum, field: :held, default: 0},
      {:sold_out, :count, query: live.(:sold_out)},
      {:low, :count, query: live.(:low)}
    ])
  end

  defp batches(%{site_id: site_id} = user) do
    action = if site_id, do: :read, else: :master_read
    opts = [actor: user, tenant: site_id]

    expected =
      Batch
      |> Ash.Query.for_read(action, %{}, opts)
      |> Ash.Query.filter(state == :expected)
      |> Ash.aggregate!([{:batches, :count}, {:next_on, :min, field: :expected_on}])

    coming =
      BatchLine
      |> Ash.Query.for_read(action, %{}, opts)
      |> Ash.Query.filter(batch.state == :expected)
      |> Ash.sum!(:quantity, default: 0)

    Map.put(expected, :coming, coming)
  end

  @doc """
  What the units on the shelves cost: in the store's currency, or for every store summed in USD at each store's own
  rate. Nothing for somebody who may not read a cost.
  """
  @spec worth(map()) :: worth() | nil
  def worth(user) do
    if AccessPermissions.match?(user, %{}, permissions: @catalogue), do: summed(user)
  end

  defp summed(%{site_id: nil}) do
    {known, unknown} = costs() |> @repo.all() |> Enum.map(&in_shared/1) |> Enum.split_with(& &1)

    %{
      money: Enum.reduce(known, money(0, @shared), &Money.add(&2, &1)),
      without_rate: length(unknown)
    }
  end

  defp summed(%{site_id: site_id}) do
    query = costs()

    case @repo.all(from([_level, _variant, store] in query, where: store.site_id == ^site_id)) do
      [{_site_id, currency, minor}] -> %{money: money(minor, currency), without_rate: 0}
      [] -> nil
    end
  end

  # One sum a store: Ash has no group by.
  defp costs do
    from(level in StockLevel,
      join: variant in "mishka_commerce_variants",
      on: variant.id == level.variant_id,
      join: store in StoreProfile,
      on: store.site_id == level.site_id,
      group_by: [store.site_id, store.currency],
      select:
        {store.site_id, store.currency,
         type(sum(level.on_shelf * coalesce(variant.cost_minor, 0)), :integer)}
    )
  end

  defp in_shared({_site_id, @shared, minor}), do: money(minor, @shared)

  defp in_shared({site_id, currency, minor}) do
    with %Rates{} = rates <- Rates.of(site_id),
         {:ok, money} <- Rates.convert(rates, money(minor, currency), @shared) do
      money
    else
      _no_rate -> nil
    end
  end

  defp money(minor, currency) do
    {:ok, money} = Money.new(minor, currency)
    money
  end
end
