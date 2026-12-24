# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Hooks.Page.Headers do
  @moduledoc """
  The headers of a page behind a link of an email, on `web:response:before_security_headers`, where the CMS has set its own. The key in
  the address is all it takes to open the page, so the page is kept nowhere (`no-store`), tells no other site where a visitor came from
  (`no-referrer`) and is in no search engine.

  The page where an order is paid lets its form end up on any `https:` address: a browser asks `form-action` about where a press leads in
  the end too, and the page of a provider is anywhere.
  """

  use MishkaInstaller.Event.Hook,
    event: "web:response:before_security_headers",
    initial: %{priority: 61}

  import Plug.Conn

  alias MishkaCommerce.Mail.LinkPages

  @policies ["content-security-policy", "content-security-policy-report-only"]

  @impl true
  def call(%Plug.Conn{path_info: ["admin" | _pages]} = conn), do: {:reply, conn}

  def call(%Plug.Conn{assigns: %{current_site: %{name: site}}} = conn) do
    case LinkPages.at(conn.request_path, site) do
      nil ->
        {:reply, conn}

      {:pay, _key} ->
        conn = conn |> private() |> leading_out()
        {:reply, conn}

      {_kind, _key} ->
        {:reply, private(conn)}
    end
  end

  def call(conn), do: {:reply, conn}

  @doc "`conn` with the headers of an address that is somebody's alone."
  @spec private(Plug.Conn.t()) :: Plug.Conn.t()
  def private(conn) do
    conn
    |> put_resp_header("cache-control", "no-store")
    |> put_resp_header("referrer-policy", "no-referrer")
    |> put_resp_header("x-robots-tag", "noindex, nofollow")
  end

  @doc "`conn` whose forms may lead to any `https:` address, where the page of a provider is."
  @spec leading_out(Plug.Conn.t()) :: Plug.Conn.t()
  def leading_out(conn) do
    for name <- @policies, policy <- get_resp_header(conn, name), reduce: conn do
      conn ->
        put_resp_header(conn, name, String.replace(policy, ~r/form-action [^;]*/, "\\0 https:"))
    end
  end
end
