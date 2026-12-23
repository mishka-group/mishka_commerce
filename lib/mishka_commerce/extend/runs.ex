# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Runs do
  @moduledoc """
  Counts what the plugins do, in the memory of the node, and writes it once a minute (`MishkaCommerce.Extend.PluginDay`), so a
  plugin on a busy event costs no write of its own. It hears the telemetry of `MishkaCommerce.PluginRun` and of
  `MishkaCommerce.Failure.guarded/3`:

    * each question asked and each notice told, how long it took and with what it failed. A plugin that refuses has done its work;
    * a question that was stopped because the plugin took too long, as the failure `no answer in time`;
    * a failure of a plugin of a list, which counts as a run too. Its runs that go well are not counted.

  What failed while nobody's store was asked about is in the log alone, and Commerce's own pieces are not counted. At ten
  thousand different counts it takes no new one until the next minute, and a write that fails is dropped: a count of health is
  not worth holding the memory of the node. How often it writes is `every:` of
  `config :mishka_commerce, MishkaCommerce.Extend.Runs`; `flush/1` writes one store now.
  """

  use GenServer

  alias MishkaCommerce.Extend.{Installed, PluginDay}
  alias MishkaCommerce.Failure

  @table __MODULE__
  @most 10_000
  @plugin [:mishka_cms, :commerce_plugin]
  @events [@plugin ++ [:run, :stop], @plugin ++ [:refused], @plugin ++ [:failed]]
  @too_long "no answer in time"

  @doc false
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @doc "The failure of a plugin that took too long."
  @spec too_long() :: String.t()
  def too_long, do: @too_long

  @doc "Writes what was counted of one store now, in the process that asks."
  @spec flush(String.t()) :: :ok
  def flush(site_id), do: write(&(&1 == site_id))

  @doc false
  @spec heard(:telemetry.event_name(), map(), map(), nil) :: :ok
  def heard([_cms, _plugin, :run, :stop], %{duration: duration}, about, nil),
    do: add(about, about.event, about.failure, duration)

  def heard(
        [_cms, _plugin, :refused],
        _count,
        %{reason: :timeout, plugin: "" <> key} = about,
        nil
      ),
      do: add(Map.put(about, :key, key), about.event, @too_long, 0)

  def heard([_cms, _plugin, :failed], _count, about, nil),
    do: add(about, to_string(about.function), about.failure, 0)

  def heard(_event, _count, _about, _config), do: :ok

  defp add(%{site_id: site_id} = about, event, failure, duration) when is_binary(site_id) do
    plugin = about[:key] || Installed.key(about.module)

    if plugin && not Installed.own?(plugin) do
      key = {site_id, Date.utc_today(), plugin, event, String.slice(failure || "", 0, 200)}
      count(key, System.convert_time_unit(duration, :native, :microsecond))
    end

    :ok
  end

  defp add(_about, _event, _failure, _duration), do: :ok

  defp count(key, took) do
    now = System.os_time(:microsecond)

    if :ets.member(@table, key) or :ets.info(@table, :size) < @most do
      :ets.update_counter(@table, key, [{2, 1}, {3, took}], {key, 0, 0, now})
      :ets.update_element(@table, key, {4, now})
    end
  rescue
    ArgumentError -> :not_running
  end

  @impl true
  def init(nil) do
    Process.flag(:trap_exit, true)
    :ets.new(@table, [:named_table, :public, write_concurrency: true])
    :ok = :telemetry.attach_many(__MODULE__, @events, &__MODULE__.heard/4, nil)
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

  def handle_info(_another, state), do: {:noreply, state}

  @impl true
  def terminate(_reason, _state) do
    :telemetry.detach(__MODULE__)
    write(fn _every -> true end)
  end

  defp write(of?) do
    keys = for {key, _count, _took, _at} <- :ets.tab2list(@table), of?.(elem(key, 0)), do: key

    keys
    |> Enum.flat_map(&:ets.take(@table, &1))
    |> Enum.group_by(fn {key, _count, _took, _at} -> elem(key, 0) end)
    |> Enum.each(fn {site_id, counted} -> insert(site_id, counted) end)
  end

  defp insert(site_id, counted) do
    counted
    |> Enum.map(&fact/1)
    |> Ash.bulk_create(PluginDay, :system_count,
      tenant: site_id,
      authorize?: false,
      return_errors?: true
    )
    |> case do
      %Ash.BulkResult{status: :success} ->
        :ok

      %Ash.BulkResult{errors: errors} ->
        class = errors |> List.wrap() |> Ash.Error.to_error_class()
        Failure.log("Writing the runs of the plugins", :error, class, [])
    end
  end

  defp fact({{_site_id, day, plugin, event, failure}, count, took, at}) do
    %{
      day: day,
      plugin: plugin,
      event: event,
      failure: failure,
      count: count,
      took_us: took,
      last_at: DateTime.from_unix!(at, :microsecond)
    }
  end
end
