# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.AtOnce do
  @moduledoc """
  Several people doing something at the very same moment, each on a database connection of their own, for a rule
  that rests on a lock or a unique index:

      use ExUnit.Case, async: false

      test "the last mug is sold once" do
        AtOnce.committed(fn ->
          world = world() |> store(:kiln) |> live(:mug)
          answers = AtOnce.run(5, fn _n -> take(world, :mug) end)
          assert Enum.count(answers, &match?({:ok, _}, &1)) == 1
        end)
      end

  The sandbox of the other tests gives a test one connection, on which two things never happen at once. Here
  the rows are committed, so the test takes no sandbox (no `MishkaCommerce.Test.Case`), its stores have names
  of their own as in every test, and they are deleted after it, whatever happened.

  The module is never async: the async tests already use as many connections as the pool has, so people who each
  take one more leave the others waiting, and two such tests side by side delete each other's stores.
  """

  import Ecto.Query, only: [from: 2]

  alias Ecto.Adapters.SQL.Sandbox
  alias MishkaCmsCore.Accounts.User
  alias MishkaCmsCore.Runtime.Site

  @patience 15_000

  @doc "Runs `fun` on a connection that commits, then deletes the sites and the people it made."
  @spec committed((-> result)) :: result when result: term()
  def committed(fun) when is_function(fun, 0) do
    Sandbox.unboxed_run(repo(), fn ->
      before = ids()

      try do
        fun.()
      after
        [sites, users] = Enum.zip_with(ids(), before, &(&1 -- &2))
        repo().delete_all(from(user in User, where: user.id in ^users))
        repo().delete_all(from(site in Site, where: site.id in ^sites))
      end
    end)
  end

  @doc """
  `fun` for each number from 1 to `people`, all let go together, and what each answered. A person starts when
  everybody has their connection. One who fails fails the test after the others are done, so what was committed is
  deleted all the same.
  """
  @spec run(pos_integer(), (pos_integer() -> result)) :: [result] when result: term()
  def run(people, fun) when is_integer(people) and is_function(fun, 1) do
    test = self()

    tasks = for number <- 1..people, do: Task.async(fn -> waits(test, number, fun) end)

    for %{pid: pid} <- tasks do
      receive do
        {:ready, ^pid} -> :ok
      after
        @patience -> raise "a person never got a database connection"
      end
    end

    Enum.each(tasks, &send(&1.pid, :go))

    tasks
    |> Task.await_many(@patience)
    |> Enum.map(fn
      {:answered, result} -> result
      {:failed, kind, reason, stacktrace} -> :erlang.raise(kind, reason, stacktrace)
    end)
  end

  defp waits(test, number, fun) do
    Sandbox.unboxed_run(repo(), fn ->
      repo().query!("SELECT 1")
      send(test, {:ready, self()})

      receive do
        :go -> answered(fun, number)
      end
    end)
  end

  defp answered(fun, number) do
    {:answered, fun.(number)}
  catch
    kind, reason -> {:failed, kind, reason, __STACKTRACE__}
  end

  defp ids,
    do: Enum.map([Site, User], &repo().all(from(row in &1, select: row.id)))

  defp repo, do: Application.fetch_env!(:mishka_cms_core, :repo)
end
