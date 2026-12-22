# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.StoreName do
  @moduledoc "The name of the store a person looks at, for the words of a page."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.States.SiteState

  @doc "The name of the site, or nothing on All stores."
  @spec of(String.t() | nil) :: String.t() | nil
  def of(nil), do: nil

  def of(site_id) do
    case SiteState.get(site_id) do
      {:ok, %{name: name}} -> name
      {:error, :not_found} -> gettext("this store")
    end
  end
end
