# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.ProductExportController do
  @moduledoc """
  Hands an admin the file of the products (`MishkaCommerce.Catalogue.ProductExport`), which the page asks for in a hidden
  frame, so the page stays where it is.

  Everything is read as the person signed in: their own store, and for a master the one the page was on (`site`), or every
  store. Who may not read the products gets the 404 of a missing page.
  """

  use Phoenix.Controller, formats: [:html]

  alias MishkaCmsCore.ErrorsExceptions.NotFoundError
  alias MishkaCommerce.Catalogue.ProductExport

  @filters ~w(state type q mark)

  @doc "The address of the file of what is asked for."
  @spec path(ProductExport.wanted(), String.t() | nil) :: String.t()
  def path(wanted, site_id) do
    query =
      wanted.filters
      |> Map.take(@filters)
      |> Map.merge(%{"columns" => Enum.join(wanted.columns, ",")})
      |> put("ids", wanted[:ids] && Enum.join(wanted.ids, ","))
      |> put("site", site_id)

    "/admin/dashboard/commerce/products/export?" <> URI.encode_query(query)
  end

  defp put(query, _key, nothing) when nothing in [nil, ""], do: query
  defp put(query, key, value), do: Map.put(query, key, value)

  @doc false
  def show(%{assigns: %{current_user: %{id: _id} = user}} = conn, params) do
    wanted = %{
      filters:
        for(
          {key, value} <- params,
          key in @filters,
          is_binary(value),
          into: %{},
          do: {key, value}
        ),
      ids: uuids(params["ids"]),
      columns: listed(params["columns"])
    }

    case may?(user) and site(user, params["site"]) do
      false -> missing()
      :error -> missing()
      {:ok, site_id} -> send_file(conn, ProductExport.stream(wanted, scope(user, site_id)))
    end
  end

  def show(_conn, _params), do: missing()

  defp may?(user) do
    MishkaCmsCore.Accounts.Checks.AccessPermissions.match?(user, %{},
      permissions: MishkaCommerceWeb.SidebarMenu.permissions("commerce.products")
    )
  end

  defp site(%{site_id: site_id}, _asked) when is_binary(site_id), do: {:ok, site_id}
  defp site(_master, nil), do: {:ok, nil}
  defp site(_master, asked), do: Ecto.UUID.cast(asked)

  defp scope(user, nil), do: [actor: user]
  defp scope(user, site_id), do: [actor: user, tenant: site_id]

  defp listed(text) when is_binary(text), do: String.split(text, ",", trim: true)
  defp listed(_none), do: nil

  defp uuids(nil), do: nil
  defp uuids(text), do: for(id <- listed(text) || [], {:ok, id} <- [Ecto.UUID.cast(id)], do: id)

  # Written whole before it is sent, so a read that fails is an error page and never half a file.
  defp send_file(conn, lines) do
    path = Plug.Upload.random_file!("commerce-products")
    lines |> Stream.into(File.stream!(path)) |> Stream.run()

    send_download(conn, {:file, path},
      filename: "products-#{Date.to_iso8601(Date.utc_today())}.csv",
      content_type: "text/csv"
    )
  end

  defp missing, do: raise(NotFoundError, message: "File not found")
end
