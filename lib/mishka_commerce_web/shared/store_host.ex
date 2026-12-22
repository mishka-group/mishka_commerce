# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.StoreHost do
  @moduledoc "The host a store is served on, for an address the page gives to somebody else, such as a payment provider."

  alias MishkaCmsCore.Runtime.States.SiteState

  @doc "The host of the site, or nothing on All stores and for a site that is not loaded."
  @spec of(String.t() | nil) :: String.t() | nil
  def of(nil), do: nil

  def of(site_id) do
    case SiteState.get(site_id) do
      {:ok, %{host: host}} -> host
      {:error, :not_found} -> nil
    end
  end
end
