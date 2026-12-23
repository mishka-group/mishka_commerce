# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.EmailTextsExportController do
  @moduledoc """
  Hands an admin the file of the words of the store's emails (`MishkaCommerce.Mail.TextsExport`), which the page Emails asks for in a
  hidden frame. Who does not keep the storefront of that store gets the 404 of a missing page.
  """

  use Phoenix.Controller, formats: [:html]

  alias MishkaCmsCore.ErrorsExceptions.NotFoundError
  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerce.Mail.TextsExport
  alias MishkaCommerce.Storefront.Keeper

  @doc "The address of the file of a store with these columns."
  @spec path(String.t(), [String.t()]) :: String.t()
  def path(site_id, columns) do
    "/admin/dashboard/commerce/emails/export?" <>
      URI.encode_query(%{"site" => site_id, "columns" => Enum.join(columns, ",")})
  end

  @doc false
  def show(%{assigns: %{current_user: %{id: _id} = user}} = conn, %{"site" => site} = params) do
    with {:ok, site_id} <- Ecto.UUID.cast(site),
         :ok <- Keeper.check(user, site_id) do
      send_download(conn, {:binary, TextsExport.file(site_id, listed(params["columns"]))},
        filename: "emails-#{Date.to_iso8601(TimeZones.today(site_id))}.csv",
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
