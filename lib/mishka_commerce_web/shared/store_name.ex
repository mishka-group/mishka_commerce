# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.StoreName do
  @moduledoc """
  The name of the store a person looks at, for the words of a page: the title its site has in the settings of the CMS, which
  its mails and its pages use too, and the name of the site while it has none.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCmsCore.Settings

  @doc "The name of the store, or nothing on All stores. Both are read from memory."
  @spec of(String.t() | nil) :: String.t() | nil
  def of(nil), do: nil

  def of(site_id) do
    case SiteState.get(site_id) do
      {:ok, %{name: name}} -> titled(site_id, name)
      {:error, :not_found} -> gettext("this store")
    end
  end

  defp titled(site_id, name) do
    case Settings.get_own("site.title", name, site_id) do
      title when is_binary(title) and title != "" -> title
      _none -> name
    end
  end
end
