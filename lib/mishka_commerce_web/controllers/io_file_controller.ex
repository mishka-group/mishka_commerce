# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.IoFileController do
  @moduledoc """
  Hands a person the file of their own export (`MishkaCommerce.Io.Run`), in pieces, so its size does not matter.

  The link is made as the page of the run draws its button (`path/3`): it lasts ten minutes, and opens the file for the person who
  asked for it alone, while they may open the list. Anybody else, and an old link, gets the 404 of a missing page. Nothing on the way
  keeps a copy.
  """

  use Phoenix.Controller, formats: [:html]

  import Plug.Conn

  require Ash.Query

  alias MishkaCmsCore.ErrorsExceptions.NotFoundError
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Io.{Files, Formats, Run}

  @doc "The address of the file of `run`, for `person` and for ten minutes."
  @spec path(Phoenix.LiveView.Socket.t(), struct(), map()) :: String.t()
  def path(socket, %{id: id} = run, person),
    do:
      "/admin/dashboard/commerce/io/#{id}/file?" <>
        URI.encode_query(key: Files.sign(socket, run, person))

  @doc false
  def show(%{assigns: %{current_user: %{id: _id} = user}} = conn, %{"id" => id, "key" => key}) do
    with {:ok, ^id} <- Files.opened(conn, key, user),
         {:ok, %{has_file: true} = run} <- run(id, user) do
      hand_over(conn, run)
    else
      _none -> missing()
    end
  end

  def show(_conn, _params), do: missing()

  defp run(id, %{site_id: site_id} = user) do
    Run
    |> Ash.Query.for_read(Reader.action(site_id, :read, :master_read), %{}, Reader.opts(user))
    |> Ash.Query.filter(id == ^id)
    |> Ash.Query.load(:has_file)
    |> Ash.read_one()
  end

  # sobelow_skip ["XSS.ContentType"]
  defp hand_over(conn, run) do
    conn =
      conn
      |> merge_resp_headers([
        {"cache-control", "private, no-store"},
        {"x-content-type-options", "nosniff"},
        {"content-disposition", ~s(attachment; filename="#{run.file_name}")}
      ])
      |> put_resp_content_type(content_type(run))
      |> send_chunked(200)

    run
    |> Files.stream(:out)
    |> Enum.reduce_while(conn, fn piece, conn ->
      case chunk(conn, piece) do
        {:ok, conn} -> {:cont, conn}
        {:error, _closed} -> {:halt, conn}
      end
    end)
  end

  defp content_type(%{format: key, site_id: site_id}) do
    case Formats.fetch(key, site_id) do
      {:ok, format} -> Formats.facts(format).content_type
      :error -> "application/octet-stream"
    end
  end

  defp missing, do: raise(NotFoundError, message: "File not found")
end
