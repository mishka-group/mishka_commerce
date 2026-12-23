# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.KeeperFile do
  @moduledoc """
  A CSV file for who keeps the storefront: of their own store, and for a master of the one the page was on. Anybody else gets the 404 of
  a missing page.
  """

  alias MishkaCmsCore.ErrorsExceptions.NotFoundError
  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerce.Storefront.Keeper

  @doc "Sends what `file` makes of the store, its reader and the columns asked for (nil for all), as `<name>-<today>.csv`."
  @spec send_file(Plug.Conn.t(), map(), String.t(), (String.t(), map(), [String.t()] | nil ->
                                                       String.t())) :: Plug.Conn.t()
  def send_file(
        %{assigns: %{current_user: %{id: _id} = user}} = conn,
        %{"site" => site} = params,
        name,
        file
      ) do
    with {:ok, site_id} <- Ecto.UUID.cast(site),
         :ok <- Keeper.check(user, site_id) do
      Phoenix.Controller.send_download(
        conn,
        {:binary, file.(site_id, user, listed(params["columns"]))},
        filename: "#{name}-#{Date.to_iso8601(TimeZones.today(site_id))}.csv",
        content_type: "text/csv"
      )
    else
      _not_theirs -> missing()
    end
  end

  def send_file(_conn, _params, _name, _file), do: missing()

  defp listed(text) when is_binary(text), do: String.split(text, ",", trim: true)
  defp listed(_none), do: nil

  defp missing, do: raise(NotFoundError, message: "File not found")
end
