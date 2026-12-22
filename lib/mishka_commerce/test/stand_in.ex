# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.StandIn do
  @moduledoc """
  A plugin a test writes as one function, for its own store: it answers a question or hears a notice of
  `MishkaCommerce.Events`. `MishkaCommerce.Test.answer/3` and `MishkaCommerce.Test.hear/2` put one in.

  There is one module for each event a run stands in on, made when it is first asked for, and it does
  nothing for a store with no function of its own. So the tests that use it run side by side.
  """

  alias MishkaCommerce.Events
  alias MishkaCommerce.Plugin.Question
  alias MishkaCommerce.Test.Desk

  @last 100
  @modules Map.new(Events.questions() ++ Events.notices(), fn "commerce:" <> name = event ->
             {event,
              Module.concat(__MODULE__, name |> String.replace(":", "_") |> Macro.camelize())}
           end)

  @doc "Stands in on `event` for the store with `fun`, from now on."
  @spec put(String.t(), String.t(), (map() -> term())) :: :ok
  def put(site_id, event, fun) when is_function(fun, 1) do
    :ok = event |> module() |> Desk.join(event, %{priority: @last, extra: [%{ephemeral: true}]})
    Desk.keep(site_id, event, fun)
  end

  defp module(event) do
    module = Map.fetch!(@modules, event)
    :global.trans({module, self()}, fn -> defined(module, event) end)
  end

  defp defined(module, event) do
    case :erlang.module_loaded(module) do
      true ->
        module

      false ->
        code =
          quote do
            @moduledoc false
            def call(payload), do: unquote(__MODULE__).call(unquote(event), payload)
          end

        {:module, ^module, _code, _defined} =
          Module.create(module, code, Macro.Env.location(__ENV__))

        module
    end
  end

  @doc false
  def call(event, %{site_id: site_id} = payload) do
    case Desk.kept(site_id, event) do
      nil -> {:reply, payload}
      fun -> payload |> fun.() |> Question.reply(payload)
    end
  end
end
