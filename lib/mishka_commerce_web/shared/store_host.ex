# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.StoreHost do
  @moduledoc """
  The host a store is served on, for an address the page gives to somebody else, such as a payment provider, and the store of the host a
  request asked for.
  """

  alias MishkaCmsCore.Runtime.States.SiteState

  @doc """
  The site of the address, whoever asks. The tenant of a request is the one of who is signed in, and a master has none, so what a buyer opens
  goes by this.
  """
  @spec asked(Plug.Conn.t()) :: String.t() | nil
  def asked(%{assigns: %{current_site: %{id: id}}}), do: id
  def asked(_no_site), do: nil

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
