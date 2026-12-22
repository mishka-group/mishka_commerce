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

  alias MishkaCmsCore.Test.Factory, as: Core

  alias MishkaCommerce.Buyers.{
    Address,
    Consent,
    Customer,
    CustomerEvent,
    CustomerNote,
    StoreCredit
  }

  alias MishkaCommerce.Catalogue.{
    Bundle,
    OptionType,
    Photo,
    Product,
    ProductText,
    RelatedProduct,
    Variant
  }

  alias MishkaCommerce.Pay
  alias MishkaCommerce.Store.{SavedView, ShownCurrency, StoreProfile}
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.Factory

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

  def row(Customer, store), do: customer(store)

  def row(Address, store),
    do: Factory.create!(store, Address, Map.merge(of(store), %{city: "Portland", country: "US"}))

  def row(CustomerNote, store),
    do: Factory.create!(store, CustomerNote, Map.put(of(store), :text, "Kind"))

  def row(Consent, store), do: Factory.create!(store, Consent, of(store))

  def row(CustomerEvent, store) do
    Factory.create!(store, CustomerEvent, Map.put(of(store), :kind, :added),
      action: :system_write
    )
  end

  def row(StoreCredit, store) do
    given = Map.merge(of(store), %{amount: 500, reason: "A gift", source: :gift})
    Factory.create!(store, StoreCredit, given, actor: Test.actor(store, :owner))
  end

  def row(Product, store), do: product(store)
  def row(ProductText, store), do: part(store, :texts)
  def row(OptionType, store), do: part(store, :options)
  def row(Variant, store), do: part(store, :variants)
  def row(Photo, store), do: part(store, :photos)

  def row(Bundle, store) do
    %{id: id} = part(store, :variants)
    part(store, :parts, %{parts: [%{part_variant_id: id, quantity: 1}]})
  end

  def row(RelatedProduct, store) do
    %{id: id} = product(store)
    part(store, :related, %{related: [%{related_product_id: id}]})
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

  defp customer(store),
    do: Factory.create!(store, Customer, %{name: "Mara", email: Core.unique_email("mara")})

  defp of(store), do: %{customer_id: customer(store).id}

  defp part(%{site: %{id: site_id}} = store, part, content \\ %{options: [size()]}) do
    [row | _others] =
      store
      |> product(content)
      |> Ash.load!([part], tenant: site_id, authorize?: false)
      |> Map.fetch!(part)

    row
  end

  defp size, do: %{name: "Size", values: ["S"]}

  defp product(%{site: %{id: site_id}} = store, content \\ %{}) do
    content =
      Map.merge(content, %{
        texts: [%{language: "en", name: Factory.unique("Mug")}],
        photos: [%{media_id: Core.create_media!(site_id: site_id, type: :images).id}]
      })

    Factory.create!(store, Product, %{content: content})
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
