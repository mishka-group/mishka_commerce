# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.PluginRun do
  @moduledoc """
  The one way a `commerce:*` event runs (ADR 0001): `ask/4` before Commerce does something, `tell/3`
  after it did.

  ## A question fails closed

  `ask/4` answers `{:ok, payload}` or `{:refuse, sentence}`. A plugin refuses with a sentence
  (`MishkaCommerce.Plugin.Question`); a plugin that raises, exits, answers something else, takes too
  long or is started but not loaded refuses as well, with a sentence that names it. A question no
  plugin of the store answers costs no process and no query.

  The plugins run in a process of their own under the limit (`limit:`, 2 seconds). That process has
  its own database connection, so **ask before you open the transaction**: it does not see what is
  not committed.

  ## A notice never fails its caller

  `tell/3` answers `:ok` at once and runs the plugins, then Commerce's own listeners
  (`c:MishkaCommerce.Area.listeners/0`), in a supervised process. **Tell after commit.** One that
  fails is logged and counted, and the others still hear it. A name that is not in
  `MishkaCommerce.Events` is a mistake in the code and raises in both.

  ## Another package's hook

  A plain mishka_installer hook on a `commerce:*` event runs too, for every store: it has no key and
  so no switch. In a question it refuses by putting a sentence under `:refuse` in the payload.

  ## Telemetry

    * `[:mishka_cms, :commerce_plugin, :run, :start | :stop | :exception]`, a span for each plugin of
      Commerce's contracts that ran: `%{event:, plugin:, module:, site_id:, outcome:}`, the outcome
      (on `:stop`) `:ok` or `:refused`;
    * `[:mishka_cms, :commerce_plugin, :refused]`, once for each question refused: `%{event:, site_id:,
      plugin:, reason:}`, the reason `:refused`, `:raised`, `:exited`, `:timeout`, `:wrong_reply` or
      `:cannot_run`;
    * `[:mishka_cms, :commerce_plugin, :told]`, once a notice was handed to everybody: `%{event:,
      site_id:, outcome:}`, the outcome `:ok`, `:raised` or `:cannot_run`.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Logger

  alias MishkaCommerce.{Areas, Events, Plugins}
  alias MishkaGervaz.Messages
  alias MishkaInstaller.Event.{Hook, ModuleStateCompiler}

  @supervisor MishkaCommerce.TaskSupervisor
  @run [:mishka_cms, :commerce_plugin, :run]
  @refused [:mishka_cms, :commerce_plugin, :refused]
  @told [:mishka_cms, :commerce_plugin, :told]
  @limit 2_000

  @questions Events.questions()
  @notices Events.notices()

  @doc "The supervisor the plugins run under, started by `MishkaCommerce.Application`."
  @spec supervisor() :: module()
  def supervisor, do: @supervisor

  @doc """
  Asks the plugins of `event` about `payload` for the store `site_id`. `limit:` is how long all of
  them may take together, in milliseconds.

      with {:ok, %{order: order}} <-
             PluginRun.ask(Events.order_before_place(), %{order: order}, site_id) do
        place(order)
      end
  """
  @spec ask(String.t(), map(), String.t(), keyword()) :: {:ok, map()} | {:refuse, String.t()}
  def ask(event, payload, site_id, opts \\ [])

  def ask(event, payload, site_id, opts)
      when event in @questions and is_map(payload) and is_binary(site_id) do
    asked = Map.put(payload, :site_id, site_id)

    case answered?(event, site_id) do
      true ->
        event
        |> limited(asked, site_id, Keyword.get(opts, :limit, @limit))
        |> decide(event, site_id)

      false ->
        {:ok, asked}
    end
  end

  # A chain with a started plugin that is not loaded is asked whatever the store switched off: it
  # cannot say which plugin it is missing.
  defp answered?(event, site_id) do
    case ModuleStateCompiler.event_module(event) do
      nil ->
        false

      compiled ->
        compiled.mode() != :ok or Enum.any?(Plugins.running(event), &Plugins.on?(&1, site_id))
    end
  end

  defp limited(event, payload, site_id, limit) do
    ref = make_ref()
    meta = %{site_id: site_id, event: event, asker: {self(), ref}}

    run =
      Messages.in_caller_locale(fn ->
        Hook.call(event, payload, cannot_run: :cannot_run, raised: :raised, meta: meta)
      end)

    task = Task.Supervisor.async_nolink(@supervisor, run)

    answer = Task.yield(task, limit) || Task.shutdown(task, :brutal_kill)
    {answer, last_at(ref, nil)}
  end

  # The plugin that was running last: the one to name when the answer is not its own.
  defp last_at(ref, module) do
    receive do
      {^ref, :at, next} -> last_at(ref, next)
    after
      0 -> module
    end
  end

  defp decide({{:ok, %{refuse: sentence}}, at}, event, site_id)
       when is_binary(sentence) and sentence != "",
       do: refuse(:refused, sentence, at, event, site_id)

  defp decide({{:ok, payload}, _at}, _event, _site_id) when is_map(payload), do: {:ok, payload}

  defp decide({answer, at}, event, site_id) do
    reason = reason(answer)
    refuse(reason, sentence(reason, name(at)), at, event, site_id)
  end

  defp reason({:ok, reason}) when reason in [:raised, :cannot_run], do: reason
  defp reason({:ok, _other}), do: :wrong_reply
  defp reason({:exit, _reason}), do: :exited
  defp reason(nil), do: :timeout

  defp refuse(reason, sentence, at, event, site_id) do
    :telemetry.execute(@refused, %{count: 1}, %{
      event: event,
      site_id: site_id,
      plugin: at && Plugins.plugin_key(at),
      reason: reason
    })

    {:refuse, sentence}
  end

  defp name(nil), do: gettext("A plugin of this store")
  defp name(module), do: module.info().label

  defp sentence(:timeout, plugin),
    do:
      gettext("{$plugin} did not answer in time, so nothing was done. Try again.", plugin: plugin)

  defp sentence(:cannot_run, plugin),
    do: gettext("{$plugin} is on but could not be started, so nothing was done.", plugin: plugin)

  defp sentence(_failed, plugin),
    do: gettext("{$plugin} stopped with an error, so nothing was done.", plugin: plugin)

  @doc """
  Tells everybody who listens on `event` that it happened, after commit. Always `:ok`, at once.

      PluginRun.tell(Events.order_paid(), %{order: order}, order.site_id)
  """
  @spec tell(String.t(), map(), String.t()) :: :ok
  def tell(event, payload, site_id)
      when event in @notices and is_map(payload) and is_binary(site_id) do
    told = Map.put(payload, :site_id, site_id)
    meta = %{site_id: site_id, event: event, asker: nil}

    {:ok, _pid} =
      Task.Supervisor.start_child(@supervisor, fn ->
        event
        |> Hook.call(told, cannot_run: :cannot_run, raised: :raised, meta: meta)
        |> told(event, told, site_id)
      end)

    :ok
  end

  defp told(answer, event, payload, site_id) do
    Enum.each(Areas.listeners(), &listen(&1, event, payload, site_id))

    :telemetry.execute(@told, %{count: 1}, %{
      event: event,
      site_id: site_id,
      outcome: if(answer in [:raised, :cannot_run], do: answer, else: :ok)
    })
  end

  defp listen(listener, event, payload, site_id),
    do: isolated(listener, event, fn -> listener.heard(event, payload, site_id) end)

  @doc false
  @spec answer(module(), map(), map() | nil) :: {:reply, map()} | {:reply, :halt, map()}
  def answer(module, payload, meta) do
    meta = meta(meta, payload, module)

    case Plugins.on?(module, meta.site_id) do
      true ->
        at(meta.asker, module)

        span(module, meta, fn -> payload |> module.ask(meta.site_id) |> reply(payload) end)

      false ->
        {:reply, payload}
    end
  end

  defp at(nil, _module), do: :ok
  defp at({asker, ref}, module), do: send(asker, {ref, :at, module})

  defp reply({:ok, answered}, _payload) when is_map(answered), do: {{:reply, answered}, :ok}

  defp reply({:refuse, sentence}, payload) when is_binary(sentence) and sentence != "",
    do: {{:reply, :halt, Map.put(payload, :refuse, sentence)}, :refused}

  defp reply(other, _payload),
    do:
      raise(
        ArgumentError,
        "ask/2 answers {:ok, map} or {:refuse, sentence}, got: #{inspect(other)}"
      )

  @doc false
  @spec hand(module(), map(), map() | nil) :: {:reply, map()}
  def hand(module, payload, meta) do
    meta = meta(meta, payload, module)

    if Plugins.on?(module, meta.site_id),
      do: isolated(module, meta.event, fn -> span(module, meta, heard(module, payload, meta)) end)

    {:reply, payload}
  end

  defp heard(module, payload, %{site_id: site_id}),
    do: fn -> {module.heard(payload, site_id), :ok} end

  # A hook called without PluginRun (another package firing the event itself) has no meta of ours.
  defp meta(%{site_id: _site_id, asker: _asker} = meta, _payload, _module), do: meta

  defp meta(_other, payload, module),
    do: %{site_id: payload[:site_id], event: module.config(:__event__), asker: nil}

  defp span(module, %{event: event, site_id: site_id}, fun) do
    metadata = %{
      event: event,
      plugin: Plugins.plugin_key(module),
      module: module,
      site_id: site_id
    }

    :telemetry.span(@run, metadata, fn ->
      {result, outcome} = fun.()
      {result, Map.put(metadata, :outcome, outcome)}
    end)
  end

  # What another package's code does here must not stop the next listener from hearing the notice.
  defp isolated(module, event, fun) do
    fun.()
    :ok
  catch
    kind, reason ->
      Logger.error(
        "[MishkaCommerce] #{inspect(module)} failed on #{event}: " <>
          Exception.format(kind, reason, __STACKTRACE__)
      )
  end
end
