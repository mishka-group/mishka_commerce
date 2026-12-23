# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Failure do
  @moduledoc """
  What may be written down about code that failed: which error, where, and nothing it was working on.

  A shop's values are a buyer's: an email, an address, a cart's key, an amount. An exception's message,
  an exit's reason and a stacktrace's arguments can all carry them, and a log, a telemetry handler or a
  page that shows a plugin's health keeps them. So Commerce logs a failure through here and nowhere else
  (`test/mishka_commerce/safe_failures_test.exs` fails on another way):

      try do
        plugin.heard(payload, site_id)
      catch
        kind, reason ->
          Failure.log("The plugin MyShop.Tell", kind, reason, __STACKTRACE__)
      end

  logs

      [MishkaCommerce] The plugin MyShop.Tell failed: KeyError
          (my_shop 1.0.0) lib/my_shop/tell.ex:12: MyShop.Tell.heard/2

  and `text/2` is its first half, for a page, a row or telemetry.
  """

  require Logger

  @typedoc "How the code ended, as `catch` gives it."
  @type kind :: :error | :exit | :throw

  @doc """
  The failure in a word or two: the name of the exception, or the sort of value it exited with or threw.

      iex> MishkaCommerce.Failure.text(:error, %KeyError{key: :email, term: %{email: "a@b.c"}})
      "KeyError"
      iex> MishkaCommerce.Failure.text(:exit, {:timeout, {GenServer, :call, ["a@b.c"]}})
      "exit with a tuple of 2 that starts with :timeout"
  """
  @spec text(kind(), term()) :: String.t()
  def text(:error, reason) do
    %module{} = Exception.normalize(:error, reason, [])
    inspect(module)
  end

  def text(kind, value) when kind in [:exit, :throw], do: "#{kind} with #{shape(value)}"

  @doc "Logs that `what` failed, with `text/2` and where: each function by its arity, never its arguments."
  @spec log(String.t(), kind(), term(), Exception.stacktrace()) :: :ok
  def log(what, kind, reason, stacktrace) do
    Logger.error(
      "[MishkaCommerce] #{what} failed: #{text(kind, reason)}\n#{Exception.format_stacktrace(places(stacktrace))}"
    )
  end

  @doc """
  Runs `function` of a plugin. What it raises is logged without what it was given, and is an `:error` to the caller, who
  says what then holds. The health of the plugin counts it (`MishkaCommerce.Extend.Runs`) through the telemetry event
  `[:mishka_cms, :commerce_plugin, :failed]`, whose `site_id` is the store among the arguments: the last one when it is an
  id, or that of a record. It is nil when none says.

      iex> MishkaCommerce.Failure.guarded(String, :upcase, ["a"])
      {:ok, "A"}
  """
  @spec guarded(module(), atom(), [term()]) :: {:ok, term()} | :error
  def guarded(plugin, function, arguments) do
    {:ok, apply(plugin, function, arguments)}
  catch
    kind, reason ->
      log("#{inspect(plugin)}.#{function}", kind, reason, __STACKTRACE__)

      :telemetry.execute([:mishka_cms, :commerce_plugin, :failed], %{count: 1}, %{
        module: plugin,
        function: function,
        site_id: store(arguments),
        failure: text(kind, reason)
      })

      :error
  end

  defp store(arguments) do
    with last when is_binary(last) <- List.last(arguments),
         {:ok, site_id} <- Ecto.UUID.cast(last) do
      site_id
    else
      _no_id -> Enum.find_value(arguments, &of_record/1)
    end
  end

  defp of_record(%{site_id: site_id}) when is_binary(site_id), do: site_id
  defp of_record(_another), do: nil

  # The error's details in a frame's location can hold values as well: only the file and line stay.
  defp places(stacktrace) do
    Enum.map(stacktrace, fn
      {module, function, arity, location} ->
        {module, function, arity(arity), Keyword.take(location, [:file, :line])}

      {function, arity, location} ->
        {function, arity(arity), Keyword.take(location, [:file, :line])}
    end)
  end

  defp arity(arguments) when is_list(arguments), do: length(arguments)
  defp arity(arity), do: arity

  @doc """
  The sort of a value, for a message about a wrong one: never what is in it.

      iex> MishkaCommerce.Failure.shape({:ok, "a@b.c"})
      "a tuple of 2 that starts with :ok"
      iex> MishkaCommerce.Failure.shape(%{"a@b.c" => 1})
      "a map"
  """
  @spec shape(term()) :: String.t()
  def shape(%module{}), do: "a %#{inspect(module)}{}"
  def shape(value) when is_map(value), do: "a map"
  def shape(value) when is_atom(value), do: inspect(value)
  def shape(value) when is_binary(value), do: "a text"
  def shape(value) when is_number(value), do: "a number"
  def shape(value) when is_list(value), do: "a list"

  def shape(value) when is_tuple(value) and tuple_size(value) > 0 and is_atom(elem(value, 0)),
    do: "a tuple of #{tuple_size(value)} that starts with #{inspect(elem(value, 0))}"

  def shape(value) when is_tuple(value), do: "a tuple of #{tuple_size(value)}"
  def shape(_value), do: "a value of another sort"
end
