# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.EmailTextsExportController do
  @moduledoc """
  Hands an admin the file of the words of the store's emails (`MishkaCommerce.Mail.TextsExport`), which the page Emails asks for in a
  hidden frame. Who does not keep the storefront of that store gets the 404 of a missing page.
  """

  use Phoenix.Controller, formats: [:html]

  alias MishkaCommerce.Mail.TextsExport
  alias MishkaCommerceWeb.Shared.KeeperFile

  @doc "The address of the file of a store with these columns."
  @spec path(String.t(), [String.t()]) :: String.t()
  def path(site_id, columns) do
    "/admin/dashboard/commerce/emails/export?" <>
      URI.encode_query(%{"site" => site_id, "columns" => Enum.join(columns, ",")})
  end

  @doc false
  def show(conn, params),
    do:
      KeeperFile.send_file(conn, params, "emails", fn site_id, _user, columns ->
        TextsExport.file(site_id, columns)
      end)
end
