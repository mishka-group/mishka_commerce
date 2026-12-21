# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.FailureTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias MishkaCommerce.Failure

  doctest Failure

  @email "buyer.of.a.cup@example.com"

  test "a log names the error and each function by its arity, and nothing they were given" do
    log =
      capture_log(fn ->
        try do
          # Called with a value it has no clause for, a function is in the stacktrace with it.
          Enum.each([%{email: @email}], &String.upcase/1)
        catch
          kind, reason -> Failure.log("The plugin", kind, reason, __STACKTRACE__)
        end
      end)

    assert log =~ "The plugin failed: FunctionClauseError"
    assert log =~ "String.upcase/2"
    refute log =~ @email
  end

  test "an Erlang error, an exit, a throw and any value are told by their sort" do
    assert Failure.text(:error, {:badmatch, @email}) == "MatchError"
    assert Failure.text(:error, {@email, 1}) == "ErlangError"
    assert Failure.text(:throw, @email) == "throw with a text"

    for value <- [@email, [@email], {@email}, %{@email => 1}, URI.parse(@email), fn -> @email end],
        do: refute(Failure.shape(value) =~ @email)
  end
end
