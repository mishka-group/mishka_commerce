# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.CountingTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import ExUnit.CaptureLog

  alias MishkaCommerceWeb.Shared.Counting

  defmodule Part do
    @moduledoc false
    use Phoenix.LiveComponent

    @impl true
    def update(%{counted: counted}, socket), do: {:ok, assign(socket, :counted, counted)}
    def update(%{id: id}, socket), do: {:ok, assign(socket, id: id, counted: nil)}

    @impl true
    def render(assigns) do
      ~H"""
      <p id={@id}>part {@counted || "waits"}</p>
      """
    end
  end

  defmodule Page do
    @moduledoc false
    use Phoenix.LiveView

    @impl true
    def mount(_params, %{"test" => test}, socket) do
      new_socket =
        socket
        |> Counting.attach()
        |> Counting.ask(:one, asks(test, :one))
        |> Counting.ask(:two, asks(test, :two))

      {:ok, new_socket}
    end

    @impl true
    def handle_info(:news, socket), do: {:noreply, Counting.again(socket)}
    def handle_info(:press, socket), do: {:noreply, Counting.now(socket)}

    def handle_info({:part, test}, socket) do
      Counting.ask_page(Part, "part", asks(test, :part))
      {:noreply, socket}
    end

    # The test answers each question itself, so it says when a count is done and what it comes to.
    defp asks(test, key) do
      fn ->
        send(test, {:asked, key, self()})

        receive do
          :die -> raise ArgumentError, "a buyer's address"
          answer -> answer
        end
      end
    end

    @impl true
    def render(assigns) do
      ~H"""
      <p>one {@one || "waits"}, two {@two || "waits"}</p>
      <.live_component module={Part} id="part" />
      """
    end
  end

  setup %{conn: conn} do
    {:ok, view, html} = live_isolated(conn, Page, session: %{"test" => self()})
    assert html =~ "one waits, two waits"
    %{view: view}
  end

  defp answer(key, with) do
    assert_receive {:asked, ^key, count}
    refute_received {:asked, _another, _pid}
    done = Process.monitor(count)
    send(count, with)
    assert_receive {:DOWN, ^done, :process, ^count, _reason}
  end

  defp both(view) do
    answer(:one, 1)
    answer(:two, 2)
    at_rest(view)
  end

  test "the page is there before its numbers, which are asked one after the other", %{view: view} do
    assert render(view) =~ "one waits, two waits"
    answer(:one, 1)
    answer(:two, 2)
    assert at_rest(view) =~ "one 1, two 2"
  end

  test "ten pieces of news are one count, and one more at the end of the minute", %{view: view} do
    both(view)
    for _news <- 1..10, do: send(view.pid, :news)
    answer(:one, 3)
    answer(:two, 4)
    assert render(view) =~ "one 3, two 4"
    refute_received {:asked, _key, _pid}

    send(view.pid, Counting.tick())
    answer(:one, 5)
    answer(:two, 6)
    assert render(view) =~ "one 5, two 6"
    send(view.pid, Counting.tick())
    assert render(view) =~ "one 5, two 6"
    refute_received {:asked, _key, _pid}
  end

  test "a press does not wait for the minute, and an answer asked again meanwhile is not shown",
       %{
         view: view
       } do
    both(view)
    send(view.pid, :press)
    assert_receive {:asked, :one, late}
    send(view.pid, :press)
    render(view)
    done = Process.monitor(late)
    send(late, "old")
    assert_receive {:DOWN, ^done, :process, ^late, _reason}
    answer(:two, 4)
    answer(:one, 5)
    assert render(view) =~ "one 5, two 4"
  end

  test "a part of the page asks too, and is told", %{view: view} do
    both(view)
    send(view.pid, {:part, self()})
    answer(:part, 7)
    assert at_rest(view) =~ "part 7"
  end

  test "a count that fails leaves the old number, and is logged without what it was given", %{
    view: view
  } do
    both(view)

    log =
      capture_log(fn ->
        send(view.pid, :press)
        answer(:one, :die)
        answer(:two, 8)
        assert render(view) =~ "one 1, two 8"
      end)

    assert log =~ "a count of a page failed: ArgumentError"
    refute log =~ "[MishkaCommerce] a count of a page failed: ArgumentError a buyer's"
  end
end
