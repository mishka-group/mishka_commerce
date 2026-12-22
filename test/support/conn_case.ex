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

    case tags[:store] do
      true -> Map.put(served, :store, MishkaCommerce.Test.open(served.site))
      _not_yet -> served
    end
  end

  @doc "A connection signed in as an admin of `site` who holds `permissions`."
  @spec admin_conn(struct(), [String.t()]) :: Plug.Conn.t()
  defdelegate admin_conn(site, permissions), to: Admin, as: :narrow_conn

  @doc "`text` without the marks a formatted message carries."
  @spec unmarked(String.t()) :: String.t()
  defdelegate unmarked(text), to: Text

  @doc """
  Waits until the page has nothing left to do: no message in its box and no async that runs. A press that goes from a
  form to the page and on to a table is one wait, however many messages it takes. Answers the page's HTML.
  """
  @spec at_rest(struct()) :: String.t()
  def at_rest(view) do
    Phoenix.LiveViewTest.render(view)
    html = Phoenix.LiveViewTest.render_async(view, 2_000)

    case Process.info(view.pid, :message_queue_len) do
      {:message_queue_len, waiting} when waiting > 0 -> at_rest(view)
      _none_or_gone -> html
    end
  end

  @doc "The words of the element `data-testid`, without the marks a formatted message carries. `nil` when it is not drawn."
  @spec words(struct(), String.t()) :: String.t() | nil
  def words(view, testid) do
    view
    |> Phoenix.LiveViewTest.render()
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
      |> Phoenix.LiveViewTest.render()
      |> LazyHTML.from_document()
      |> LazyHTML.query("#{selector} [phx-target]")
      |> LazyHTML.attribute("phx-target")

    view
    |> Phoenix.LiveViewTest.with_target("[data-phx-component='#{target}']")
    |> Phoenix.LiveViewTest.render_click(event, values)
  end
end
