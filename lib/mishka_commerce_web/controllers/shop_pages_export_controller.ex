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

  alias MishkaCommerce.Storefront.PagesExport
  alias MishkaCommerceWeb.Shared.KeeperFile

  @doc "The address of the file of a store with these columns."
  @spec path(String.t(), [String.t()]) :: String.t()
  def path(site_id, columns) do
    "/admin/dashboard/commerce/storefront/export?" <>
      URI.encode_query(%{"site" => site_id, "columns" => Enum.join(columns, ",")})
  end

  @doc false
  def show(conn, params),
    do: KeeperFile.send_file(conn, params, "shop-pages", &PagesExport.file/3)
end
