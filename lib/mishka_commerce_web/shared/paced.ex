# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.Paced do
  @moduledoc """
  Reads a page again when the store changes, and at most once a second however much changes. One order that is paid
  writes several rows, and each says so to every page that is open.

      socket |> Topics.subscribe(...) |> Paced.attach(&refresh/1)

  The first change is shown at once. What comes in the second after it is shown together, at its end. The page then has no
  `handle_info/2` for `{:commerce, _, _, _}` of its own, and still reads again by itself after a press.
  """

  alias MishkaGervaz.Table.Web.Live, as: Table
  alias Phoenix.LiveView
  alias Phoenix.LiveView.Socket

  @pause 1000
  @held :commerce_paced
  @tick :commerce_paced_tick

  @doc "Has `refresh` run for the changes of the store, once a second at most."
  @spec attach(Socket.t(), (Socket.t() -> Socket.t())) :: Socket.t()
  def attach(socket, refresh) when is_function(refresh, 1),
    do: LiveView.attach_hook(socket, @held, :handle_info, &heard(&1, &2, refresh))

  @doc "Has the page's gervaz tables of these ids read their rows again."
  @spec tables([String.t()]) :: :ok
  def tables(ids),
    do: Enum.each(ids, &LiveView.send_update(Table, id: &1, gervaz_refresh: true))

  @doc "Whether the page of `private` (of its socket) still has a change to show."
  @spec waiting?(map()) :: boolean()
  def waiting?(private), do: private[@held] == :again

  @doc "The message that ends the pause now, for a test that does not wait."
  @spec tick() :: atom()
  def tick, do: @tick

  defp heard({:commerce, _area, _moment, _about}, socket, refresh) do
    case socket.private[@held] do
      nil -> {:halt, read(socket, refresh)}
      _in_the_pause -> {:halt, LiveView.put_private(socket, @held, :again)}
    end
  end

  defp heard(@tick, socket, refresh) do
    case socket.private[@held] do
      :again -> {:halt, read(socket, refresh)}
      _nothing_came -> {:halt, LiveView.put_private(socket, @held, nil)}
    end
  end

  defp heard(_another, socket, _refresh), do: {:cont, socket}

  defp read(socket, refresh) do
    Process.send_after(self(), @tick, @pause)
    socket |> refresh.() |> LiveView.put_private(@held, :resting)
  end
end
