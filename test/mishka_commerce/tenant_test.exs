# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.TenantTest do
  use MishkaCommerce.Test.TenantCase,
    domain: MishkaCommerce,
    except: [
      MishkaCommerce.EventLog,
      MishkaCommerce.Pay.InboxEvent,
      MishkaCommerce.Pay.WebhookRejection
    ],
    async: true

  alias MishkaCommerce.Pay
  alias MishkaCommerce.Store.{SavedView, StoreProfile}
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.Factory

  @impl true
  def row(StoreProfile, %{profile: profile}), do: profile

  def row(SavedView, %{site: site} = store) do
    MishkaCommerce.save_view!(
      %{page: "orders", name: "To ship", scope: :store, filters: %{"state" => "to_ship"}},
      actor: Test.actor(store, :packer),
      tenant: site.id
    )
  end

  def row(Pay.Connection, store) do
    Factory.create!(store, Pay.Connection, %{
      provider: "stripe",
      test_keys: MishkaCommerce.Test.Pay.made_up("stripe", :test)
    })
  end

  def row(Pay.Way, store) do
    Factory.create!(store, Pay.Way, %{provider: "paypal", position: 0}, action: :system_keep)
  end

  def row(resource, %{site: %{id: id}}) do
    now = DateTime.utc_now()
    Ash.Seed.seed!(resource, Map.put(seeded(resource, now), :site_id, id), tenant: id)
  end

  # Written only from a provider's word, which `test/mishka_commerce/pay` proves.
  defp seeded(Pay.Payment, now) do
    %{
      provider: "stripe",
      provider_id: "pi_1",
      key_set: :test,
      status: :paid,
      amount: Decimal.new(1),
      currency: "USD",
      synced_at: now
    }
  end

  defp seeded(Pay.Checkout, _now) do
    %{
      cart_id: Ecto.UUID.generate(),
      cart_version: "v1",
      attempt: 1,
      way: "stripe:card",
      provider: "stripe",
      key_set: :test,
      total_minor: 1,
      currency: "USD"
    }
  end

  defp seeded(Pay.Dispute, now) do
    %{
      provider: "stripe",
      provider_id: "du_1",
      key_set: :test,
      payment_id: "pi_1",
      status: :needs_response,
      amount: Decimal.new(1),
      currency: "USD",
      synced_at: now
    }
  end

  defp seeded(Pay.OfflinePayment, now) do
    %{
      payment_id: "off_1",
      request_key: "one",
      status: :pending,
      amount: Decimal.new(1),
      currency: "USD",
      opened_at: now
    }
  end

  defp seeded(Pay.TaxRegistration, _now),
    do: %{country: "DE", provider: "stripe", key_set: :test}
end
