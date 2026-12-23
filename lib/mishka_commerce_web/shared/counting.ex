# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.Counting do
  @moduledoc """
  The numbers of a page that take a while, such as how many products fit a rule: the page draws at once, and each number comes
  when it is counted, one after the other, so an open page never asks the database for two at a time.

      socket
      |> Counting.attach()
      |> Counting.ask(:numbers, fn -> Collections.numbers(user) end)

  puts the answer in the assign `numbers`, which is nil until then. Nothing is asked for the first draw of a page, before its
  socket is there. `ask/3` with a key that was asked before asks the new question, and shows the old number meanwhile.

  A live component asks its page: `Counting.ask_page(__MODULE__, id, fun)`, and is updated with `counted: answer`.

  `again/1` is for the news of the store: it asks everything once more, at most once a minute, however much is sold meanwhile.
  `now/1` is for what the person of the page did, and does not wait.

  A question that fails is logged (`MishkaCommerce.Failure`) and leaves the number that was there, and the next one is asked.
  """

  import Phoenix.LiveView,
    only: [attach_hook: 4, connected?: 1, put_private: 3, send_update: 2]

  alias MishkaCommerce.Failure
  alias MishkaGervaz.Messages
  alias Phoenix.Component
  alias Phoenix.LiveView.Socket

  @held :commerce_counting
  @tick :commerce_counting_tick
  @every :timer.minutes(1)

  @typedoc "Where an answer goes: an assign of the page, or a live component."
  @type key :: atom() | {module(), String.t()}

  @doc "Makes the page one that counts."
  @spec attach(Socket.t()) :: Socket.t()
  def attach(socket) do
    socket
    |> put_private(@held, %{asked: %{}, line: [], busy: nil, pause: nil})
    |> attach_hook(@held, :handle_info, &heard/2)
    |> attach_hook(@held, :handle_async, &counted/3)
  end

  @doc "Asks `question` for `key`, after those that stand in line."
  @spec ask(Socket.t(), key(), (-> term())) :: Socket.t()
  def ask(socket, key, question) when is_function(question, 0) do
    if connected?(socket),
      do: socket |> known(key) |> line_up(%{key => question}) |> next(),
      else: known(socket, key)
  end

  defp known(socket, key) when is_atom(key), do: Component.assign_new(socket, key, fn -> nil end)
  defp known(socket, _component), do: socket

  @doc "Asks `question` of the page the live component `id` is on."
  @spec ask_page(module(), String.t(), (-> term())) :: :ok
  def ask_page(component, id, question) when is_function(question, 0) do
    send(self(), {@held, {component, id}, question})
    :ok
  end

  @doc "Asks everything once more, now, or at the end of the minute since the last time."
  @spec again(Socket.t()) :: Socket.t()
  def again(%{private: %{@held => %{pause: nil}}} = socket), do: now(socket)

  def again(%{private: %{@held => held}} = socket),
    do: put_private(socket, @held, %{held | pause: :again})

  @doc "Whether the page of `private` (of its socket) will ask again at the end of the minute."
  @spec waiting?(map()) :: boolean()
  def waiting?(private), do: match?(%{@held => %{pause: :again}}, private)

  @doc "The message that ends the minute now, for a test that does not wait."
  @spec tick() :: atom()
  def tick, do: @tick

  @doc "Asks everything once more now."
  @spec now(Socket.t()) :: Socket.t()
  def now(%{private: %{@held => %{asked: asked} = held}} = socket) do
    if is_nil(held.pause), do: Process.send_after(self(), @tick, @every)

    socket
    |> put_private(@held, %{held | pause: :resting})
    |> line_up(asked)
    |> next()
  end

  defp line_up(%{private: %{@held => held}} = socket, questions) do
    line = Enum.uniq(held.line ++ Map.keys(questions))
    put_private(socket, @held, %{held | asked: Map.merge(held.asked, questions), line: line})
  end

  defp next(
         %{private: %{@held => %{busy: nil, line: [key | line], asked: asked} = held}} = socket
       ) do
    socket
    |> put_private(@held, %{held | busy: key, line: line})
    |> Messages.start_async(@held, Map.fetch!(asked, key))
  end

  defp next(socket), do: socket

  defp heard({@held, key, question}, socket), do: {:halt, ask(socket, key, question)}

  defp heard(@tick, %{private: %{@held => held}} = socket) do
    rested = put_private(socket, @held, %{held | pause: nil})
    {:halt, if(held.pause == :again, do: now(rested), else: rested)}
  end

  defp heard(_another, socket), do: {:cont, socket}

  defp counted(@held, answer, %{private: %{@held => %{busy: key} = held}} = socket) do
    new_socket =
      socket
      |> put_private(@held, %{held | busy: nil})
      |> shown(key, answer, held)
      |> next()

    {:halt, new_socket}
  end

  defp counted(_another, _answer, socket), do: {:cont, socket}

  defp shown(socket, key, {:ok, answer}, %{line: line}),
    do: if(key in line, do: socket, else: given(socket, key, answer))

  defp shown(socket, _key, {:exit, reason}, _held) do
    {kind, reason, stacktrace} = died(reason)
    Failure.log("a count of a page", kind, reason, stacktrace)
    socket
  end

  defp died({%{__exception__: true} = error, [_ | _] = stacktrace}),
    do: {:error, error, stacktrace}

  defp died(reason), do: {:exit, reason, []}

  defp given(socket, {component, id}, answer) do
    send_update(component, id: id, counted: answer)
    socket
  end

  defp given(socket, key, answer), do: Component.assign(socket, key, answer)
end
