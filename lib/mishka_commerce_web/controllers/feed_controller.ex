# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FeedController do
  @moduledoc """
  Sends a feed of the shop, `GET /commerce/feed/:format` (`MishkaCommerce.Storefront.Feeds`), as it was built last. Everything in it
  is on the pages of the shop too, so it asks for nobody; a feed that is off, not built yet, or of a site that is no store
  answers 404.

  A reader that has the file already (`If-None-Match`) is told so and sent nothing. A plugin names the type of its
  file, so a browser is told to run nothing of it.
  """

  use Phoenix.Controller, formats: []

  import Plug.Conn

  alias MishkaCmsCore.Install.Extensions
  alias MishkaCommerce.Storefront.Feeds
  alias MishkaCommerceWeb.Shared.StoreHost

  @doc "The file, a part at a time."
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"format" => key}) do
    site_id = StoreHost.asked(conn)

    with true <- is_binary(site_id) and Extensions.active?(site_id, :mishka_commerce),
         {:ok, file} <- Feeds.file(site_id, key) do
      fresh(conn, file)
    else
      _none -> send_resp(conn, 404, "")
    end
  end

  defp fresh(conn, %{built_at: built_at} = file) do
    tag = ~s("#{DateTime.to_unix(built_at, :microsecond)}")

    conn =
      conn
      |> put_resp_header("etag", tag)
      |> put_resp_header("cache-control", "public, max-age=600")
      |> put_resp_header("x-content-type-options", "nosniff")
      |> put_resp_header("content-security-policy", "default-src 'none'; sandbox")

    if tag in get_req_header(conn, "if-none-match"),
      do: send_resp(conn, 304, ""),
      else: sent(conn, file)
  end

  # sobelow_skip ["XSS.ContentType"]
  defp sent(conn, file) do
    conn = conn |> put_resp_content_type(file.content_type) |> send_chunked(200)

    Enum.reduce_while(file.body, conn, fn part, conn ->
      case chunk(conn, part) do
        {:ok, conn} -> {:cont, conn}
        {:error, _reader_left} -> {:halt, conn}
      end
    end)
  end
end
