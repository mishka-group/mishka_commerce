# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.PluginRun do
  @moduledoc """
  The one way a `commerce:*` event runs (ADR 0001): `ask/4` before Commerce does something, `tell/4`
  after it did. Both walk the plugins started on the event, in the installer's order, without the ones
  the store switched off (ADR 0009). Which those are is settled once, as the event starts: a switch
  turned meanwhile counts from the next one.

  ## A question fails closed

  `ask/4` answers `{:ok, payload}` or `{:refuse, sentence}`. A question no plugin of the store answers
  costs no process and no query. Otherwise each plugin is asked in turn, and:

    * **the first refusal is the answer.** No later plugin is asked, so none can undo it;
    * **a refusal in any form refuses**: `{:refuse, sentence}`, or `:refuse` or `"refuse"` in the payload
      whatever its value. One without a sentence to show gets ours;
    * a plugin that raises, throws, exits, takes too long, is started but not loaded, stops the others
      with no refusal, or answers anything but a plain map refuses as well, with a sentence that names
      it;
    * **only what the question says may change is taken from an answer**
      (`MishkaCommerce.Events.changes/1`). Every other key stays as the caller gave it, left out or
      changed. What is taken is still another package's input: check it as you check a form's.

  The plugins run in a process of their own under the limit (`limit:`, 2 seconds). That process has
  its own database connection, so **ask before you open the transaction**: it does not see what is
  not committed.

  ## A notice never fails its caller

  `tell/4` answers `:ok` at once and hands the payload to each plugin in a supervised process. **Tell after commit.** One that
  fails is logged and counted, and the others still hear it, whatever it answers. So does one that takes longer than its limit
  (`limit:`, 10 seconds for each): it is stopped, and the next one hears it.

  A server that stops takes the process with it, and nobody tells that notice again. What must be told for sure, such as a call to a
  webhook, stands on `MishkaCommerce.Extend.Happening` instead, which `MishkaCommerce.Resources.Changes.Tell` writes in the
  transaction.

  An event that is not in `MishkaCommerce.Events` is a mistake in the code and raises in both.

  ## Another package's hook

  A plain mishka_installer hook on a `commerce:*` event runs too, for every store: it has no key and
  so no switch. In a question it refuses by putting `:refuse` in the payload.

  ## What is written down

  Nothing of the payload: a failure is logged by `MishkaCommerce.Failure`, and telemetry has the names
  below. A plugin's own logs, and those of a process it starts, are its own.

  ## Telemetry

    * `[:mishka_cms, :commerce_plugin, :run, :start | :stop]`, a span for each plugin that ran:
      `%{event:, plugin:, module:, site_id:}`, the plugin's key (nil for a plain hook), and on `:stop`
      an `outcome:` too, `:ok`, `:refused`, `:raised`, `:exited`, `:wrong_reply` or, for a notice, `:timeout`, with `failure:`, the
      text for a page that shows how the plugin does (nil when it did well). A plugin
      of a question stopped by the limit has no `:stop`;
    * `[:mishka_cms, :commerce_plugin, :refused]`, once for each question refused: `%{event:, site_id:,
      plugin:, reason:}`, the reason an outcome above, `:timeout` or `:cannot_run`;
    * `[:mishka_cms, :commerce_plugin, :told]`, once a notice was handed to everybody: `%{event:,
      site_id:, outcome:}`, the outcome `:ok` or `:cannot_run`.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Logger

  alias MishkaCommerce.{Events, Failure, Plugins}
  alias MishkaCommerce.Extend.Runs
  alias MishkaGervaz.Messages
  alias MishkaInstaller.Event.ModuleStateCompiler

  @supervisor MishkaCommerce.TaskSupervisor
  @run [:mishka_cms, :commerce_plugin, :run]
  @refused [:mishka_cms, :commerce_plugin, :refused]
  @told [:mishka_cms, :commerce_plugin, :told]
  @limit 2_000
  @notice_limit 10_000
  @refusals [:refuse, "refuse"]

  @questions Events.questions()
  @notices Events.notices()

  @doc "The supervisor the plugins run under, started by `MishkaCommerce.Application`."
  @spec supervisor() :: module()
  def supervisor, do: @supervisor

  @doc """
  Asks the plugins of `event` about `payload` for the store `site_id`. `limit:` is how long all of
  them may take together, in milliseconds. `forgive:` is the key of a plugin that does not refuse by failing, though it still
  may by a sentence: the one that is being turned off.

      with {:ok, %{order: order}} <-
             PluginRun.ask(Events.order_before_place(), %{order: order}, site_id) do
        place(order)
      end
  """
  @spec ask(String.t(), map(), String.t(), keyword()) :: {:ok, map()} | {:refuse, String.t()}
  def ask(event, payload, site_id, opts \\ []) do
    asked = payload!(event, @questions, payload, site_id)

    case plugins(event, site_id) do
      {:ok, []} ->
        {:ok, asked}

      {:ok, plugins} ->
        plugins
        |> limited(event, asked, Keyword.put_new(opts, :limit, @limit))
        |> forgiven(asked, opts[:forgive])
        |> decide(event, site_id)

      :cannot_run ->
        refuse({:cannot_run, nil, nil}, event, site_id)
    end
  end

  # The message never holds what was given: whoever catches it may log it.
  defp payload!(event, events, payload, site_id) do
    given? = is_map(payload) and not is_struct(payload) and is_binary(site_id)

    if event in events and given? and not refuses?(payload) do
      Map.put(payload, :site_id, site_id)
    else
      raise ArgumentError,
            "MishkaCommerce.PluginRun takes an event of MishkaCommerce.Events, a map with no refusal " <>
              "in it and a store's id"
    end
  end

  defp plugins(event, site_id) do
    case ModuleStateCompiler.event_module(event) do
      nil -> {:ok, []}
      compiled -> plugins(compiled.mode(), event, site_id)
    end
  end

  defp plugins(:ok, event, site_id) do
    running = event |> Plugins.running() |> Enum.filter(&Plugins.on?(&1, site_id))
    {:ok, running}
  end

  # A started plugin is not loaded. Which one is not known, so no switch of the store's is asked.
  defp plugins(_error, _event, _site_id), do: :cannot_run

  defp forgiven({{:ok, _answer}, _at} = answered, _asked, _key), do: answered

  defp forgiven({_died, at} = answer, asked, key),
    do: if(key != nil and key(at) == key, do: {{:ok, {:ok, asked}}, at}, else: answer)

  defp limited(plugins, event, payload, opts) do
    ref = make_ref()
    asker = {self(), ref}

    walk =
      Messages.in_caller_locale(fn -> walk(plugins, event, payload, asker, opts[:forgive]) end)

    task = Task.Supervisor.async_nolink(@supervisor, walk)

    answer = Task.yield(task, opts[:limit]) || Task.shutdown(task, :brutal_kill)
    {answer, last_at(ref, nil)}
  end

  # The plugin that was asked last: the one to name when the walk did not come to its end.
  defp last_at(ref, module) do
    receive do
      {^ref, :at, next} -> last_at(ref, next)
    after
      0 -> module
    end
  end

  defp walk(plugins, event, payload, {asker, ref}, forgive) do
    changes = Events.changes(event)

    Enum.reduce_while(plugins, {:ok, payload}, fn plugin, {:ok, given} ->
      send(asker, {ref, :at, plugin})

      case run(plugin, event, given, &judge/1) do
        {:ok, answered} ->
          {:cont, {:ok, Map.merge(given, Map.take(answered, changes))}}

        {outcome, sentence} ->
          ended({outcome, sentence, plugin}, given, forgive)
      end
    end)
  end

  defp ended({:refused, _sentence, _plugin} = refused, _given, _forgive), do: {:halt, refused}

  defp ended({_outcome, _sentence, plugin} = failed, given, forgive) do
    if forgive != nil and key(plugin) == forgive,
      do: {:cont, {:ok, given}},
      else: {:halt, failed}
  end

  # What a plugin of a question answered, as the installer's hooks answer.
  defp judge({:reply, answered}) when is_map(answered) and not is_struct(answered),
    do: judged(answered, {:ok, answered})

  # Stopping the others is only for a refusal: they might have refused.
  defp judge({:reply, :halt, answered}) when is_map(answered) and not is_struct(answered),
    do: judged(answered, {:wrong_reply, nil})

  defp judge(_other), do: {:wrong_reply, nil}

  defp judged(answered, otherwise) do
    if refuses?(answered), do: refusal(answered), else: otherwise
  end

  defp refuses?(payload), do: Enum.any?(@refusals, &is_map_key(payload, &1))

  defp refusal(answered) do
    case Enum.find(Map.values(Map.take(answered, @refusals)), &sentence?/1) do
      nil -> {:wrong_reply, nil}
      sentence -> {:refused, sentence}
    end
  end

  defp sentence?(value),
    do: is_binary(value) and String.valid?(value) and String.trim(value) != ""

  # A plugin's code, whatever it does: the outcome with what `read` made of its answer.
  defp run(plugin, event, %{site_id: site_id} = payload, read) do
    names = %{event: event, plugin: key(plugin), module: plugin, site_id: site_id}

    :telemetry.span(@run, names, fn ->
      {{outcome, _value} = answer, failure} =
        caught("The plugin #{inspect(plugin)}", event, fn ->
          plugin |> call(payload, %{site_id: site_id, event: event}) |> read.()
        end)

      {answer, Map.merge(names, %{outcome: outcome, failure: failure})}
    end)
  end

  defp key(plugin) do
    if Plugins.contract?(plugin), do: Plugins.plugin_key(plugin), else: nil
  end

  defp call(plugin, payload, meta) do
    if Code.ensure_loaded?(plugin) and function_exported?(plugin, :call, 2),
      do: plugin.call(payload, meta),
      else: plugin.call(payload)
  end

  defp caught(what, event, fun) do
    case fun.() do
      {:wrong_reply, _value} = answer ->
        Logger.error("[MishkaCommerce] #{what} gave a wrong answer to #{event}")
        {answer, "wrong answer"}

      answer ->
        {answer, nil}
    end
  catch
    kind, reason ->
      Failure.log("#{what} on #{event}", kind, reason, __STACKTRACE__)
      {{outcome(kind), nil}, Failure.text(kind, reason)}
  end

  defp outcome(:exit), do: :exited
  defp outcome(_raised), do: :raised

  defp decide({{:ok, {:ok, payload}}, _at}, _event, _site_id), do: {:ok, payload}
  defp decide({{:ok, refused}, _at}, event, site_id), do: refuse(refused, event, site_id)

  defp decide({{:exit, _reason}, at}, event, site_id),
    do: refuse({:exited, nil, at}, event, site_id)

  defp decide({nil, at}, event, site_id), do: refuse({:timeout, nil, at}, event, site_id)

  defp refuse({reason, sentence, plugin}, event, site_id) do
    :telemetry.execute(@refused, %{count: 1}, %{
      event: event,
      site_id: site_id,
      plugin: key(plugin),
      reason: reason
    })

    {:refuse, sentence || sentence(reason, name(plugin))}
  end

  defp name(plugin) do
    if Plugins.contract?(plugin), do: plugin.info().label, else: gettext("A plugin of this store")
  end

  defp sentence(:timeout, plugin),
    do:
      gettext("{$plugin} did not answer in time, so nothing was done. Try again.", plugin: plugin)

  defp sentence(:cannot_run, plugin),
    do: gettext("{$plugin} is on but could not be started, so nothing was done.", plugin: plugin)

  defp sentence(:wrong_reply, plugin),
    do: gettext("{$plugin} stopped this and did not say why.", plugin: plugin)

  defp sentence(_failed, plugin),
    do: gettext("{$plugin} stopped with an error, so nothing was done.", plugin: plugin)

  @doc """
  Tells the plugins that listen on `event` that it happened, after commit. Always `:ok`, at once. `limit:` is how long each of
  them may take, in milliseconds.

      PluginRun.tell(Events.order_paid(), %{order: order}, order.site_id)
  """
  @spec tell(String.t(), map(), String.t(), keyword()) :: :ok
  def tell(event, payload, site_id, opts \\ []) do
    told = payload!(event, @notices, payload, site_id)
    limit = Keyword.get(opts, :limit, @notice_limit)
    {:ok, _pid} = Task.Supervisor.start_child(@supervisor, fn -> hand(event, told, limit) end)
    :ok
  end

  defp hand(event, %{site_id: site_id} = payload, limit) do
    outcome = hand(plugins(event, site_id), event, payload, limit)
    :telemetry.execute(@told, %{count: 1}, %{event: event, site_id: site_id, outcome: outcome})
  end

  defp hand({:ok, plugins}, event, payload, limit) do
    Enum.each(plugins, &hears(&1, event, payload, limit))
    :ok
  end

  defp hand(:cannot_run, event, _payload, _limit) do
    Logger.error("[MishkaCommerce] A plugin on #{event} is started but not loaded: none heard it")
    :cannot_run
  end

  defp hears(plugin, event, payload, limit) do
    heard = fn -> run(plugin, event, payload, fn _answer -> {:ok, nil} end) end
    task = Task.Supervisor.async_nolink(@supervisor, heard)

    case Task.yield(task, limit) || Task.shutdown(task, :brutal_kill) do
      {:ok, _heard} -> :ok
      {:exit, _reason} -> stopped(plugin, event, payload, :exited, "exit")
      nil -> stopped(plugin, event, payload, :timeout, Runs.too_long())
    end
  end

  defp stopped(plugin, event, %{site_id: site_id}, outcome, failure) do
    Logger.error("[MishkaCommerce] The plugin #{inspect(plugin)} on #{event}: #{failure}")

    :telemetry.execute(@run ++ [:stop], %{duration: 0}, %{
      event: event,
      plugin: key(plugin),
      module: plugin,
      site_id: site_id,
      outcome: outcome,
      failure: failure
    })
  end
end
