# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Helpers.Acting do
  @moduledoc """
  How a person of the admin writes in one store: themselves in their own, and a master on All stores as that store's
  admin. A person of one store never gets another.
  """

  alias MishkaCmsCore.Accounts.AdminSite

  @doc "The options of an action by `user` in the store `site_id`."
  @spec opts(map(), String.t()) :: keyword()
  def opts(%{site_id: nil} = master, site_id) when is_binary(site_id),
    do: [tenant: site_id, actor: AdminSite.acting(master, site_id)]

  def opts(%{site_id: site_id} = user, site_id), do: [tenant: site_id, actor: user]
end
