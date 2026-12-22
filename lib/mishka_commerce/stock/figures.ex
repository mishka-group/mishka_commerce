# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Figures do
  @moduledoc """
  The numbers above the Stock page, counted by the database for the store of the reader, or for every store when a
  master looks at all of them.
  """

  require Ash.Query

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Money
  alias MishkaCommerce.Stock.{Batch, BatchLine, Shelf}
  alias MishkaCommerce.Store.Helpers.Rates
  alias MishkaCommerce.Store.StoreProfile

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
    live = &Ash.Query.filter(Shelf, live and state == ^&1)

    Shelf
    |> Ash.Query.for_read(Reader.action(site_id, :list, :master_list), %{}, Reader.opts(user))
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
    action = Reader.action(site_id, :read, :master_read)
    opts = Reader.opts(user)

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
  rate. Nothing for somebody who may not read a cost, which is what decides here: who counts the stock need not hold
  the settings of the store, whose profile names the currency.
  """
  @spec worth(map()) :: worth() | nil
  def worth(user) do
    if AccessPermissions.match?(user, %{}, permissions: @catalogue), do: summed(user)
  end

  defp summed(%{site_id: nil} = master) do
    {known, unknown} = master |> stores() |> Enum.map(&in_shared/1) |> Enum.split_with(& &1)

    %{
      money: Enum.reduce(known, money(0, @shared), &Money.add(&2, &1)),
      without_rate: length(unknown)
    }
  end

  defp summed(user) do
    case stores(user) do
      [%{currency: currency, stock_cost_minor: minor}] ->
        %{money: money(minor, currency), without_rate: 0}

      [] ->
        nil
    end
  end

  defp stores(%{site_id: site_id} = user) do
    StoreProfile
    |> Reader.over(site_id)
    |> Ash.Query.filter(exists(stock_levels, true))
    |> Ash.Query.load(:stock_cost_minor)
    |> Ash.Query.for_read(
      Reader.action(site_id, :read, :master_read),
      %{},
      [authorize?: false] ++ Reader.opts(user)
    )
    |> Ash.read!()
  end

  defp in_shared(%{currency: @shared, stock_cost_minor: minor}), do: money(minor, @shared)

  defp in_shared(%{site_id: site_id, currency: currency, stock_cost_minor: minor}) do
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
