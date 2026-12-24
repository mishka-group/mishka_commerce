# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.LiveSwitch do
  @moduledoc """
  How every Commerce page stays live, on top of the core's `MishkaCmsCoreWeb.Live.Admin.LivePage`.

  `switch/1` is the button `MishkaCommerceWeb.Components.page_head/1` draws when it is given the page's
  `@live_held`: the core's own ("Live updates", "Updates paused" while the reader holds the page), and
  "Reconnecting" while its socket is lost.

  `tables/3` is the one line of a page's `mount`: its gervaz tables follow their resources, and stand
  still while the page is held.

      socket
      |> LiveSwitch.tables("orders", &refresh/1)

  A row changes at once. The page's own read, its numbers, runs at most once in five seconds, however busy the shop is:
  the first change is read at once, and the later ones together at the end of them. That needs the `every:` of the core's
  `LivePage.follow/3`; a core without it reads once for each burst. `config :mishka_commerce, live_every: 1_000` sets
  another time, in milliseconds.

  What the reader does themself does not wait for that: a page reads again as it says what a press did.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  import Phoenix.LiveView, only: [attach_hook: 4, send_update: 2]

  alias MishkaCmsCoreWeb.Live.Admin.LivePage
  alias MishkaCommerce.Topics
  alias MishkaGervaz.Table.Realtime
  alias MishkaGervaz.Table.Web.Live
  alias Phoenix.LiveView.JS

  @every :timer.seconds(5)

  @doc """
  Follows the `areas` of the store's news (`MishkaCommerce.Topics`), hands the page's tables their
  own broadcasts and holds both while the page is paused. `refresh` is the page's own read, given the
  socket, run once for a burst and at most once in five seconds.
  """
  @spec tables(Phoenix.LiveView.Socket.t(), String.t() | [String.t()], LivePage.refresh()) ::
          Phoenix.LiveView.Socket.t()
  def tables(socket, areas, refresh) when is_function(refresh, 1) do
    socket
    |> attach_hook(:commerce_live_hold, :handle_info, &hold_row(&1, &2, refresh))
    |> Realtime.attach()
    |> follow(areas)
  end

  @doc "Follows the `areas` of the store's news on a page with no table: what it hears it reads by itself."
  @spec follow(Phoenix.LiveView.Socket.t(), String.t() | [String.t()]) ::
          Phoenix.LiveView.Socket.t()
  def follow(socket, areas) do
    topics = fn site_id -> areas |> List.wrap() |> Enum.map(&Topics.topic(&1, site_id)) end
    LivePage.follow(socket, topics, every: every())
  end

  defp every, do: Application.get_env(:mishka_commerce, :live_every, @every)

  defp hold_row(%Phoenix.Socket.Broadcast{} = message, socket, refresh) do
    case LivePage.held(socket) do
      nil -> {:cont, socket}
      _waiting -> {:halt, LivePage.heard_row(socket, message, %{}, refresh)}
    end
  end

  defp hold_row(_message, socket, _refresh), do: {:cont, socket}

  @doc """
  The news of one row for a page with a `list` and numbers above it: the line changes at once, and `numbers`, the page's
  own read, runs once for a burst. While the page is held the row waits with the others, and the whole list is read as it goes on.
  """
  @spec heard_line(Phoenix.LiveView.Socket.t(), tuple(), String.t(), LivePage.refresh()) ::
          Phoenix.LiveView.Socket.t()
  def heard_line(socket, {:commerce, _area, moment, %{id: id}} = message, list, numbers) do
    case LivePage.held(socket) do
      nil ->
        Live.touch(list, [id], slide_in: moment == :created)
        LivePage.soon(socket, numbers)

      _waiting ->
        LivePage.heard_row(socket, message, %{}, fn socket ->
          send_update(Live, id: list, gervaz_refresh: true)
          numbers.(socket)
        end)
    end
  end

  @doc "The Live button. `held` is the page's `@live_held`."
  attr(:held, :any, default: nil)
  attr(:id, :string, default: "commerce-live")

  @spec switch(map()) :: Phoenix.LiveView.Rendered.t()
  def switch(assigns) do
    ~H"""
    <span
      id={@id}
      class="inline-flex max-[640px]:[&_button]:h-11"
      title={title(@held)}
      phx-disconnected={
        JS.hide(to: "##{@id}-on") |> JS.show(to: "##{@id}-off", display: "inline-flex")
      }
      phx-connected={JS.show(to: "##{@id}-on", display: "inline-flex") |> JS.hide(to: "##{@id}-off")}
    >
      <span id={"#{@id}-on"} class="inline-flex">
        <LivePage.live_toggle held={@held} testid={@id} />
      </span>
      <span
        id={"#{@id}-off"}
        role="status"
        data-testid={"#{@id}-reconnecting"}
        class="hidden h-10 items-center gap-2 rounded-[10px] border border-[#ecebe6] bg-white px-3 text-xs font-bold text-[#6f6d68] max-[640px]:h-11"
      >
        <span class="mk-blink size-2 rounded-full bg-[#a6a49d]"></span>
        {gettext("Reconnecting")}
      </span>
    </span>
    """
  end

  defp title(nil),
    do:
      gettext(
        "What others change shows here by itself. Press it to hold the page still while you read."
      )

  defp title(_waiting),
    do: gettext("The page stands still. Press it to see what changed meanwhile.")
end
