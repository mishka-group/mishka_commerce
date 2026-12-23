# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Keeper do
  @moduledoc """
  Who keeps the storefront of a store: a holder of `admin:dashboard:commerce:storefront` there. They may show, stop and publish the
  pages of the shop and begin its pages of rules without the permission to edit every page of the site; what is written on a
  page is changed in the page builder, by who may open it.
  """

  alias MishkaCmsCore.Settings
  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Permissions

  @doc "`:ok` for who keeps the storefront of `site_id`."
  @spec check(map() | nil, String.t()) :: :ok | {:error, Exception.t()}
  def check(nil, _site_id), do: {:error, Ash.Error.Forbidden.exception([])}

  def check(actor, site_id) do
    with {:ok, ^site_id} <- FormStore.of(site_id, actor),
         true <- Settings.permitted?(%{permission: Permissions.names(:storefront)}, actor) do
      :ok
    else
      _not_theirs -> {:error, Ash.Error.Forbidden.exception([])}
    end
  end
end
