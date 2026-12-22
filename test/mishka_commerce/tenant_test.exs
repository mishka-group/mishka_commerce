# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.TenantTest do
  use MishkaCommerce.Test.TenantCase,
    domain: MishkaCommerce,
    except: [MishkaCommerce.EventLog],
    async: true

  alias MishkaCommerce.Store.{SavedView, ShownCurrency, StoreProfile}
  alias MishkaCommerce.Test

  @impl true
  def row(StoreProfile, %{profile: profile}), do: profile

  def row(ShownCurrency, %{site: site} = store) do
    MishkaCommerce.show_currency!(%{code: "EUR", rate: "0.92"},
      actor: Test.actor(store, :owner),
      tenant: site.id
    )
  end

  def row(SavedView, %{site: site} = store) do
    MishkaCommerce.save_view!(
      %{page: "orders", name: "To ship", scope: :store, filters: %{"state" => "to_ship"}},
      actor: Test.actor(store, :packer),
      tenant: site.id
    )
  end
end
