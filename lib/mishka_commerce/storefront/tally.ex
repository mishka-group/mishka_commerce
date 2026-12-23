# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Tally do
  @moduledoc """
  Counts the searches and the pages seen in the memory of the node, and writes them once a minute, so a visit costs no write.

  Nothing of who came is counted: there is nothing to forget and nothing to ask a visitor for. A search that holds an email
  address, or a number of seven digits or more, is not counted at all, since people type those by mistake.

  What it keeps is bounded: at twenty thousand different counts it takes no new one until the next minute. A write
  that fails is kept for the next. How often it writes is `every:` of
  `config :mishka_commerce, MishkaCommerce.Storefront.Tally`. Stopping the node writes too, and `flush/1` writes now.
  """

  use GenServer

  alias MishkaCommerce.Failure
  alias MishkaCommerce.Storefront.{Feeds, SearchTerm, VisitDay, Visitor}

  @table __MODULE__
  @most 20_000
  @private ~r/@|\d[\d\s().+-]{5,}\d/u

  @doc false
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @doc "Counts a search and whether it found anything."
  @spec searched(String.t(), String.t(), boolean()) :: :ok
  def searched(site_id, typed, found?) do
    if String.length(typed) > 1 and not Regex.match?(@private, typed),
      do: add({SearchTerm, site_id, %{term: typed}}, if(found?, do: 1, else: 0))

    :ok
  end

  @doc "Counts a page seen."
  @spec seen(Visitor.t(), String.t()) :: :ok
  def seen(%{site_id: site_id, language: language, currency: currency}, kind) do
    add({VisitDay, site_id, %{kind: kind, language: language, currency: currency}}, 0)
    :ok
  end

  defp add({resource, site_id, facts}, found) do
    key = {resource, site_id, Date.utc_today(), facts}

    if :ets.member(@table, key) or :ets.info(@table, :size) < @most,
      do: :ets.update_counter(@table, key, [{2, 1}, {3, found}], {key, 0, 0})
  rescue
    ArgumentError -> :not_running
  end

  @doc """
  What the page Storefront says of the last days: the pages seen, the searches that found nothing, and how many places the
  store delivers to. They are counts and tell nobody's name, so who keeps the storefront needs no right to Shipping.
  """
  @spec numbers(String.t()) :: %{
          visits: term(),
          nothing: [SearchTerm.t()],
          zones: non_neg_integer()
        }
  def numbers(site_id) do
    scope = [tenant: site_id, authorize?: false]

    %{
      visits: MishkaCommerce.count_visits!(scope),
      nothing: MishkaCommerce.list_found_nothing!(scope ++ [query: [limit: 5]]),
      zones: scope |> MishkaCommerce.list_shipping_zones!() |> length()
    }
  end

  @doc "Notes that products of the store changed, so its feeds are built again."
  @spec changed(String.t()) :: :ok
  def changed(site_id) do
    add({Feeds, site_id, %{}}, 0)
    :ok
  end

  @doc "Writes what was counted of one store now, in the process that asks."
  @spec flush(String.t()) :: :ok | {:error, term()}
  def flush(site_id), do: write(&(&1 == site_id))

  @impl true
  def init(nil) do
    Process.flag(:trap_exit, true)
    :ets.new(@table, [:named_table, :public, write_concurrency: true])
    {:ok, nil, {:continue, :wait}}
  end

  @impl true
  def handle_continue(:wait, state) do
    every = Application.get_env(:mishka_commerce, __MODULE__, [])[:every] || to_timeout(minute: 1)
    Process.send_after(self(), :flush, every)
    {:noreply, state}
  end

  @impl true
  def handle_info(:flush, state) do
    write(fn _every -> true end)
    {:noreply, state, {:continue, :wait}}
  end

  @impl true
  def terminate(_reason, _state), do: write(fn _every -> true end)

  defp write(of?) do
    @table
    |> :ets.tab2list()
    |> Enum.filter(fn {{_resource, site_id, _day, _facts}, count, _found} ->
      count > 0 and of?.(site_id)
    end)
    |> Enum.group_by(fn {{resource, site_id, _day, _facts}, _count, _found} ->
      {resource, site_id}
    end)
    |> Enum.map(fn {{resource, site_id}, rows} -> taken(resource, site_id, rows) end)
    |> Enum.find(:ok, &(&1 != :ok))
  end

  defp taken(resource, site_id, rows) do
    Enum.each(rows, &move(&1, -1))
    result = rows |> Enum.map(&fact/1) |> insert(resource, site_id)
    with {:error, errors} <- result, do: kept(rows, errors)
    for {key, _count, _found} <- rows, do: :ets.match_delete(@table, {key, 0, 0})
    result
  end

  defp kept(rows, errors) do
    Failure.log("Writing the counts, kept for the next minute,", :error, class(errors), [])
    Enum.each(rows, &move(&1, 1))
  end

  defp class(errors), do: errors |> List.wrap() |> Ash.Error.to_error_class()

  defp move({key, count, found}, way),
    do: :ets.update_counter(@table, key, [{2, way * count}, {3, way * found}], {key, 0, 0})

  defp fact({{SearchTerm, _site_id, day, facts}, count, found}),
    do: Map.merge(facts, %{day: day, count: count, found: found})

  defp fact({{_resource, _site_id, day, facts}, count, _found}),
    do: Map.merge(facts, %{day: day, count: count})

  defp insert(_changes, Feeds, site_id), do: Feeds.changed(site_id)

  defp insert(rows, resource, site_id) do
    rows
    |> Ash.bulk_create(resource, :system_count,
      tenant: site_id,
      authorize?: false,
      return_errors?: true
    )
    |> case do
      %Ash.BulkResult{status: :success} -> :ok
      %Ash.BulkResult{errors: errors} -> {:error, errors}
    end
  end
end
