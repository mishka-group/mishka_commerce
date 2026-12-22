# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.ConnCase do
  @moduledoc """
  Test case for the admin pages: a sandboxed connection, `localhost` served as the CMS serves its
  first site (`MishkaCmsCore.Test.Admin.serve_localhost!/1`), and `conn` signed in as a master.
  `@tag :store` makes that site a store too (`MishkaCommerce.Test.open/1`), as `store`.

  A page reads its site from a cache of the whole node, so a module that uses this is `async: false`.
  """

  use ExUnit.CaseTemplate

  alias MishkaCmsCore.Test.{Admin, Text}
  alias MishkaCommerceWeb.Shared.Paced
  alias Phoenix.LiveViewTest

  @looks 200

  using do
    quote do
      @endpoint MishkaCommerce.TestEndpoint

      import Phoenix.ConnTest
      import Phoenix.LiveViewTest
      import MishkaCmsCore.Test.Factory
      import MishkaCommerce.ConnCase
    end
  end

  setup tags do
    MishkaCmsCore.DataCase.setup_sandbox(tags)
    served = Admin.serve_localhost!(%{})

    if tags[:store],
      do: Map.put(served, :store, MishkaCommerce.Test.open(served.site)),
      else: served
  end

  @doc "A connection signed in as an admin of `site` who holds `permissions`."
  @spec admin_conn(struct(), [String.t()]) :: Plug.Conn.t()
  defdelegate admin_conn(site, permissions), to: Admin, as: :narrow_conn

  @doc "`text` without the marks a formatted message carries."
  @spec unmarked(String.t()) :: String.t()
  defdelegate unmarked(text), to: Text

  @doc """
  Waits until the page has nothing left to do: no message in its box and no async that runs, in the page and in every
  component of it. A press that goes from a form to the page and on to a table is one wait, however many messages it
  takes. Answers the page's HTML, and raises for a page that never rests.

  It looks from inside the page, between two of its messages: read from the test, the two numbers would race.

  A change that a page holds back for a second (`MishkaCommerceWeb.Shared.Paced`) is shown at once.

  Another page that this one hears from comes to rest first: its work runs in its own process.
  """
  @spec at_rest(struct()) :: String.t()
  def at_rest(view), do: at_rest(view, @looks)

  defp at_rest(_view, 0), do: raise("the page is still at work after #{@looks} looks")

  defp at_rest(view, looks) do
    LiveViewTest.render(view)

    case at_work(view.pid) do
      {0, 0} ->
        LiveViewTest.render(view)

      {_messages, 0} ->
        at_rest(view, looks - 1)

      {_messages, _tasks} ->
        LiveViewTest.render_async(view)
        at_rest(view, looks - 1)
    end
  end

  defp at_work(pid) do
    test = self()

    :sys.replace_state(pid, fn %{socket: socket, components: {components, _ids, _uuids}} = state ->
      if Paced.waiting?(socket.private), do: send(self(), Paced.tick())
      {:message_queue_len, messages} = Process.info(self(), :message_queue_len)
      parts = for {_cid, {_module, _id, _assigns, private, _prints}} <- components, do: private
      tasks = Enum.sum_by([socket.private | parts], &map_size(Map.get(&1, :live_async, %{})))
      send(test, {:at_work, pid, {messages, tasks}})
      state
    end)

    receive(do: ({:at_work, ^pid, work} -> work))
  end

  @doc "The words of the element `data-testid`, without the marks a formatted message carries. `nil` when it is not drawn."
  @spec words(struct(), String.t()) :: String.t() | nil
  def words(view, testid) do
    view
    |> LiveViewTest.render()
    |> LazyHTML.from_document()
    |> LazyHTML.query(~s([data-testid="#{testid}"]))
    |> Enum.map(&(&1 |> LazyHTML.text() |> String.replace(~r/\s+/u, " ") |> String.trim()))
    |> List.first()
    |> Text.unmarked()
  end

  @doc """
  Sends the gervaz component that holds `selector`, a table or a form, an event a browser sends from JavaScript or
  from a press beside a list, which no element of the page can be clicked for.
  """
  @spec tell(struct(), String.t(), String.t(), map()) :: String.t()
  def tell(view, selector, event, values \\ %{}) do
    [target | _others] =
      view
      |> LiveViewTest.render()
      |> LazyHTML.from_document()
      |> LazyHTML.query("#{selector} [phx-target]")
      |> LazyHTML.attribute("phx-target")

    view
    |> LiveViewTest.with_target("[data-phx-component='#{target}']")
    |> LiveViewTest.render_click(event, values)
  end
end
