# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Health do
  @moduledoc """
  How the plugins did in the last thirty days: their runs, what failed, and the time they took, for one store or, for a master
  on All stores, for every one together.

      Health.of(rows, "my_shop.points")
      #=> %{runs: 1840, failed: 12, share: 0.65, took_ms: 4.2, days: [...], failures: [...]}

  `took_ms` is the time of one run, and `checkout_ms` that of one a buyer waits for. `share` is the failed runs of a hundred. From half a run in a hundred a plugin reads "Look at it" (`failing?/1`).
  """

  alias MishkaCommerce.Extend.PluginDay

  @failing 0.5

  # The moments a buyer waits for.
  @checkout ~w(
    commerce:cart:before_add commerce:checkout:before_start commerce:discount:before_apply
    commerce:tax:before_calculate commerce:order:before_place
  )
  @days 30

  @typedoc "What failed: at which event, with which error, how often and when last."
  @type failure :: %{
          event: String.t(),
          failure: String.t(),
          count: pos_integer(),
          last_at: DateTime.t()
        }

  @type t :: %{
          runs: non_neg_integer(),
          failed: non_neg_integer(),
          share: float(),
          took_ms: float() | nil,
          checkout_ms: float() | nil,
          checkout_all_ms: float(),
          last_at: DateTime.t() | nil,
          days: [%{day: Date.t(), runs: non_neg_integer(), failed: non_neg_integer()}],
          failures: [failure()]
        }

  @doc "Reads the counts the reader may see, of one plugin when it is named. `scope` has the `:actor` and the store as `:tenant`."
  @spec rows(keyword(), String.t() | nil) :: [PluginDay.t()]
  def rows(scope, plugin \\ nil)

  def rows(scope, plugin) do
    case scope[:tenant] do
      nil ->
        since = Date.add(Date.utc_today(), 1 - @days)

        filter =
          Enum.reject(
            [day: [greater_than_or_equal: since], plugin: plugin],
            &(elem(&1, 1) == nil)
          )

        MishkaCommerce.every_plugin_day!(Keyword.merge(scope, query: [filter: filter]))

      _site_id ->
        MishkaCommerce.plugin_month!(%{plugin: plugin}, scope)
    end
  end

  @doc "What `rows` say of one plugin."
  @spec of([PluginDay.t()], String.t()) :: t()
  def of(rows, plugin), do: rows |> Enum.filter(&(&1.plugin == plugin)) |> sum()

  @doc "What `rows` say together."
  @spec sum([PluginDay.t()]) :: t()
  def sum(rows) do
    failed = Enum.filter(rows, &(&1.failure != ""))
    runs = total(rows, :count)
    timed = Enum.filter(rows, &(&1.took_us > 0))
    checkout = Enum.filter(timed, &(&1.event in @checkout))

    %{
      runs: runs,
      failed: total(failed, :count),
      share: share(total(failed, :count), runs),
      took_ms: each(timed),
      checkout_ms: each(checkout),
      checkout_all_ms: total(checkout, :took_us) / 1000,
      last_at: rows |> Enum.map(& &1.last_at) |> Enum.max(DateTime, fn -> nil end),
      days: days(rows),
      failures: failures(failed)
    }
  end

  @doc "Whether so many of its runs fail that somebody has to look."
  @spec failing?(t()) :: boolean()
  def failing?(%{failed: failed, share: share}), do: failed > 0 and share >= @failing

  defp each([]), do: nil
  defp each(timed), do: total(timed, :took_us) / 1000 / total(timed, :count)

  defp share(_failed, 0), do: 0.0
  defp share(failed, runs), do: failed / runs * 100

  defp total(rows, field), do: rows |> Enum.map(&Map.fetch!(&1, field)) |> Enum.sum()

  defp days(rows) do
    by_day = Enum.group_by(rows, & &1.day)
    today = Date.utc_today()

    for back <- (@days - 1)..0//-1, day = Date.add(today, -back) do
      of_day = Map.get(by_day, day, [])

      %{
        day: day,
        runs: total(of_day, :count),
        failed: total(Enum.filter(of_day, &(&1.failure != "")), :count)
      }
    end
  end

  defp failures(failed) do
    failed
    |> Enum.group_by(&{&1.event, &1.failure})
    |> Enum.map(fn {{event, failure}, rows} ->
      %{
        event: event,
        failure: failure,
        count: total(rows, :count),
        last_at: rows |> Enum.map(& &1.last_at) |> Enum.max(DateTime)
      }
    end)
    |> Enum.sort_by(& &1.last_at, {:desc, DateTime})
  end
end
