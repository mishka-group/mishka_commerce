# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Hooks.Headers do
  @moduledoc """
  The headers of the cart, the checkout and the thanks, on `web:response:before_security_headers`, where the CMS has set its own. What they show is
  one visitor's, so a page is kept nowhere (`no-store`) and is in no search engine. The checkout lets its form end up at the page of a provider
  (`MishkaCommerce.Mail.Hooks.Page.Headers.leading_out/1`).
  """

  use MishkaInstaller.Event.Hook,
    event: "web:response:before_security_headers",
    initial: %{priority: 62}

  alias MishkaCmsCore.Runtime.States.WebRunTimeMetaDataState
  alias MishkaCommerce.Mail.Hooks.Page.Headers
  alias MishkaCommerce.Storefront.Pages

  @impl true
  def call(%Plug.Conn{path_info: ["admin" | _pages]} = conn), do: {:reply, conn}

  def call(%Plug.Conn{assigns: %{current_site: %{name: site}}} = conn) do
    case WebRunTimeMetaDataState.resolve(conn.request_path, site) do
      {:ok, %{record: record}, _captured} -> {:reply, own(conn, record, Pages.own())}
      _another_page -> {:reply, conn}
    end
  end

  def call(conn), do: {:reply, conn}

  defp own(conn, "commerce:checkout", _own),
    do: conn |> Headers.private() |> Headers.leading_out()

  defp own(conn, record, own), do: if(record in own, do: Headers.private(conn), else: conn)
end
