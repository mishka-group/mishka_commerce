# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.SafeFailuresTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Reads the code of `lib/` for what would write a buyer's data down, or run a plugin past the walk that
  fails closed.
  """

  @failure "lib/mishka_commerce/failure.ex"
  @tells [:format, :format_banner, :format_exit, :format_stacktrace, :message, :blame, :blame_mfa]

  test "a failure is logged by MishkaCommerce.Failure, and no log inspects a value" do
    assert findings(&leak/1, [@failure]) == []
  end

  test "a commerce event runs through MishkaCommerce.PluginRun" do
    assert findings(&past_the_walk/1, []) == []
  end

  test "the checks see what they are for" do
    leaks = ~S"""
    Logger.error("it failed: " <> Exception.format(kind, reason, __STACKTRACE__))
    Exception.message(error)
    Logger.warning("got #{inspect(payload)}")
    Logger.info(fn -> payload |> inspect() end)
    """

    fine = ~S"""
    Logger.error("the module #{inspect(__MODULE__)} of #{event}")
    raise ArgumentError, inspect(name)
    """

    assert length(found(leaks, &leak/1)) == 4
    assert found(fine, &leak/1) == []

    assert [_, _, _] =
             found(
               ~S"""
               Hook.call(Events.order_paid(), payload)
               MishkaInstaller.Event.Hook.call!("commerce:order:paid", payload)
               Hook.call(event, payload)
               Hook.call("dashboard:page_parts", payload)
               """,
               &past_the_walk/1
             )
  end

  defp findings(rule, except) do
    for file <- Path.wildcard("lib/**/*.ex") -- except,
        line <- file |> File.read!() |> found(rule),
        do: "#{file}:#{line}"
  end

  defp found(code, rule) do
    {_ast, lines} = code |> Code.string_to_quoted!() |> Macro.prewalk([], &{&1, rule.(&1) ++ &2})
    lines
  end

  defp leak({{:., meta, [{:__aliases__, _, [:Exception]}, name]}, _, _args}) when name in @tells,
    do: [meta[:line]]

  defp leak({{:., _, [{:__aliases__, _, [:Logger]}, _level]}, _, args}) do
    {_ast, lines} = Macro.prewalk(args, [], &{&1, inspected(&1) ++ &2})
    lines
  end

  defp leak(_other), do: []

  defp inspected({:inspect, _, [{:__MODULE__, _, _}]}), do: []
  defp inspected({:inspect, meta, args}) when is_list(args), do: [meta[:line]]
  defp inspected(_other), do: []

  # A name the code does not hold as a text could be one of ours.
  defp past_the_walk({{:., meta, [{:__aliases__, _, path}, name]}, _, [event | _rest]})
       when name in [:call, :call!] do
    case {List.last(path), event} do
      {:Hook, "commerce:" <> _} -> [meta[:line]]
      {:Hook, name} when is_binary(name) -> []
      {:Hook, _computed} -> [meta[:line]]
      _another -> []
    end
  end

  defp past_the_walk(_other), do: []
end
