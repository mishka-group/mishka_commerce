# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Desk do
  @moduledoc """
  The one process of a test run that puts plugins on the node's events for tests that run side by
  side, and holds what each test's stand-in answers (`MishkaCommerce.Test.StandIn`).

  An event is compiled for the whole node, and compiling one takes tens of milliseconds. So a plugin
  joins its event once, stays for the run, and leaves with the last test. Which store has it on is each
  store's own switch, which a test turns for its own store.
  """

  use GenServer

  alias MishkaCommerce.Plugins
  alias MishkaInstaller.Event.{Event, EventHandler}

  @table __MODULE__

  @doc "Starts the desk, once a run. `MishkaCommerce.Test.setup!/1` calls it."
  @spec open!() :: :ok
  def open! do
    case GenServer.start(__MODULE__, nil, name: __MODULE__) do
      {:ok, _desk} ->
        ExUnit.after_suite(fn _result -> GenServer.call(__MODULE__, :leave, :infinity) end)

      {:error, {:already_started, _desk}} ->
        :ok
    end
  end

  @doc "Puts `plugin` on `event` for the rest of the run, unless it is there. `record` adds to its row."
  @spec join(module(), String.t(), map()) :: :ok
  def join(plugin, event, record),
    do: GenServer.call(__MODULE__, {:join, plugin, event, record}, :infinity)

  @doc "Keeps what the test's stand-in does on `event` for the store."
  @spec keep(String.t(), String.t(), (map() -> term())) :: :ok
  def keep(site_id, event, fun) do
    :ets.insert(@table, {{site_id, event}, fun})
    :ok
  end

  @doc "Forgets it."
  @spec forget(String.t(), String.t()) :: :ok
  def forget(site_id, event) do
    :ets.delete(@table, {site_id, event})
    :ok
  end

  @doc "What stands in on `event` for the store, or nil."
  @spec kept(String.t(), String.t()) :: (map() | tuple() -> term()) | nil
  def kept(site_id, event) do
    case :ets.lookup(@table, {site_id, event}) do
      [{_key, fun}] -> fun
      [] -> nil
    end
  end

  @impl true
  def init(nil) do
    :ets.new(@table, [:named_table, :public, read_concurrency: true])
    {:ok, MapSet.new()}
  end

  @impl true
  def handle_call({:join, plugin, event, record}, _from, joined) do
    unless_running(plugin in Plugins.running(event), plugin, event, record)
    {:reply, :ok, MapSet.put(joined, plugin)}
  end

  def handle_call(:leave, _from, joined) do
    Enum.each(joined, &Event.unregister(:name, &1, false))
    {:reply, :ok, MapSet.new()}
  end

  defp unless_running(true, _plugin, _event, _record), do: :ok

  defp unless_running(false, plugin, event, record) do
    base = %{name: plugin, event: event, extension: :mishka_installer, status: :started}
    {:ok, _row} = Event.write(Map.merge(base, record))
    :ok = EventHandler.do_compile(event, :start, false)
  end
end
