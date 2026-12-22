# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.TenantTest do
  use MishkaCommerce.Test.TenantCase,
    domain: MishkaCommerce,
    except: [MishkaCommerce.EventLog],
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

  alias MishkaCommerce.Buyers.{Segment, SegmentMember}
  alias MishkaCommerce.Offers.{Discount, DiscountCode, DiscountUse}
  alias MishkaCommerce.Store.{SavedView, ShownCurrency, StoreProfile}
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.{Factory, Offers}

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

  def row(Discount, store), do: discount(store)

  def row(DiscountCode, store),
    do:
      Factory.create!(store, DiscountCode, Map.put(discount_of(store), :code, "TENANT"), system())

  def row(DiscountUse, store) do
    use =
      store
      |> discount_of()
      |> Map.merge(of(store))
      |> Map.merge(%{
        order_id: Ash.UUID.generate(),
        currency: "USD",
        amount_minor: 100,
        sales_minor: 900,
        day: ~D[2026-12-22]
      })

    Factory.create!(store, DiscountUse, use, action: :system_write)
  end

  def row(Segment, store), do: segment(store)

  def row(SegmentMember, store) do
    member = Map.put(of(store), :segment_id, segment(store).id)
    Factory.create!(store, SegmentMember, member, action: :system_join)
  end

  defp system, do: [action: :system_make]

  defp discount(store) do
    Factory.create!(store, Discount, %{name: "Ten", percent: 10, code: Offers.code()})
  end

  defp discount_of(store), do: %{discount_id: discount(store).id}

  defp segment(store) do
    conditions = [%{"field" => "mail", "op" => "is", "value" => "yes"}]
    Factory.create!(store, Segment, %{name: Factory.unique("News"), conditions: conditions})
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
end
