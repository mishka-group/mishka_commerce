# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.ShopPagesExportController do
  @moduledoc """
  Hands an admin the file of the pages of the shop (`MishkaCommerce.Storefront.PagesExport`), which the page Storefront asks for in
  a hidden frame. It is of their own store, and for a master of the one the page was on. Who does not keep the storefront gets the
  404 of a missing page.
  """

  use Phoenix.Controller, formats: [:html]

  alias MishkaCmsCore.ErrorsExceptions.NotFoundError
  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerce.Storefront.{Keeper, PagesExport}

  @doc "The address of the file of a store with these columns."
  @spec path(String.t(), [String.t()]) :: String.t()
  def path(site_id, columns) do
    "/admin/dashboard/commerce/storefront/export?" <>
      URI.encode_query(%{"site" => site_id, "columns" => Enum.join(columns, ",")})
  end

  @doc false
  def show(%{assigns: %{current_user: %{id: _id} = user}} = conn, %{"site" => site} = params) do
    with {:ok, site_id} <- Ecto.UUID.cast(site),
         :ok <- Keeper.check(user, site_id) do
      file = PagesExport.file(site_id, user, listed(params["columns"]))

      send_download(conn, {:binary, file},
        filename: "shop-pages-#{Date.to_iso8601(TimeZones.today(site_id))}.csv",
        content_type: "text/csv"
      )
    else
      _not_theirs -> missing()
    end
  end

  def show(_conn, _params), do: missing()

  defp listed(text) when is_binary(text), do: String.split(text, ",", trim: true)
  defp listed(_none), do: nil

  defp missing, do: raise(NotFoundError, message: "File not found")
end
