# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.TenantTest do
  use MishkaCommerce.Test.TenantCase,
    domain: MishkaCommerce,
    except: [
      MishkaCommerce.Catalogue.KeptEdit,
      MishkaCommerce.Custom.FieldValue,
      MishkaCommerce.EventLog,
      MishkaCommerce.Io.FilePart,
      MishkaCommerce.Io.Problem,
      MishkaCommerce.Io.Run,
      MishkaCommerce.Pay.InboxEvent,
      MishkaCommerce.Pay.WebhookRejection
    ],
    async: true

  alias MishkaCmsCore.Test.Factory, as: Core

  alias MishkaCommerce.Amount

  alias MishkaCommerce.Buyers.{
    Address,
    Consent,
    Customer,
    CustomerEvent,
    CustomerNote,
    StoreCredit
  }

  alias MishkaCommerce.Carts.{Cart, CartLine, CartReminder, Rows, Snapshot}

  alias MishkaCommerce.Catalogue.{
    Bundle,
    Collection,
    CollectionItem,
    CollectionRow,
    MenuEntry,
    OptionType,
    Photo,
    Product,
    ProductText,
    RelatedProduct,
    Variant
  }

  alias MishkaCommerce.Buyers.{Segment, SegmentMember}
  alias MishkaCommerce.Custom.{Field, RecordType, Rule, RuleRun, TypeRecord}
  alias MishkaCommerce.Delivery.{Box, LocalDelivery, PickupPoint, Shipment, ShipmentLine}
  alias MishkaCommerce.Delivery.{ShippingRate, ShippingZone, ToSend, TrackingEvent, ZoneCountry}

  alias MishkaCommerce.Extend.{
    ApiKey,
    Happening,
    PluginDay,
    PluginSettings,
    Webhook,
    WebhookDelivery
  }

  alias MishkaCommerce.Mail
  alias MishkaCommerce.Numbers.{DayTotal, HourTotal}
  alias MishkaCommerce.Offers.{Discount, DiscountCode, DiscountUse}
  alias MishkaCommerce.Orders.{Flow, FlowStep, Order, OrderEvent, OrderLine, Placing}
  alias MishkaCommerce.Pay
  alias MishkaCommerce.Returns.{CreditNote, ReasonRow, Return, ReturnLine}
  alias MishkaCommerce.Stock
  alias MishkaCommerce.Storefront.{FeedPart, ProductFeed, SearchTerm, VisitDay}

  alias MishkaCommerce.Stock.{
    BackInStockRequest,
    Batch,
    BatchLine,
    Hold,
    HoldLine,
    Location,
    Places,
    Shelf,
    StockLevel,
    StockMark,
    StockMove
  }

  alias MishkaCommerce.Store.{Mailbox, Mailboxes, SavedView, ShownCurrency, StoreProfile}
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

  def row(ShippingZone, store),
    do: Factory.create!(store, ShippingZone, %{name: "Home", countries: ["US"]})

  def row(ZoneCountry, %{site: %{id: site_id}} = store) do
    row(ShippingZone, store)
    [country] = Ash.read!(ZoneCountry, tenant: site_id, authorize?: false, page: false)
    country
  end

  def row(ShippingRate, store) do
    zone = row(ShippingZone, store)
    Factory.create!(store, ShippingRate, %{zone_id: zone.id, name: "Post", takes: "2 days"})
  end

  def row(PickupPoint, store),
    do: Factory.create!(store, PickupPoint, %{name: "Here", address: "1 Street", hours: "Always"})

  def row(LocalDelivery, store),
    do: Factory.create!(store, LocalDelivery, %{postcodes: ["97214"]})

  def row(Box, store),
    do: Factory.create!(store, Box, %{name: "Small", size: "20 × 15 × 10 cm", weight_grams: 100})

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
    given = Map.merge(of(store), %{amount: Amount.of("USD", 5), reason: "A gift", source: :gift})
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

  def row(Collection, store), do: Factory.create!(store, Collection, %{name: "Tenant"})

  def row(CollectionItem, store) do
    %{id: id} = product = product(store)
    collection = Factory.create!(store, Collection, %{name: "Tenant", product_ids: [id]})

    CollectionItem
    |> Ash.Query.for_read(:read, %{}, tenant: product.site_id, authorize?: false)
    |> Ash.read_one!()
    |> tap(fn item -> true = item.collection_id == collection.id end)
  end

  def row(MenuEntry, store) do
    %{id: id, site_id: site_id} =
      Factory.create!(store, Collection, %{name: "Tenant", in_menu: true})

    Ash.get!(MenuEntry, id, tenant: site_id, authorize?: false)
  end

  def row(CollectionRow, store) do
    %{id: id, site_id: site_id} = product(store)
    Ash.get!(CollectionRow, id, tenant: site_id, authorize?: false)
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
        amount: Amount.of("USD", 1),
        delivery: Amount.of("USD", 0),
        sales: Amount.of("USD", 9),
        day: ~D[2026-12-22]
      })

    Factory.create!(store, DiscountUse, use, action: :system_write)
  end

  def row(Cart, store) do
    facts = %{visitor: Factory.unique("visitor"), language: "en"}
    Ash.create!(Cart, facts, [action: :system_open] ++ as_system(store))
  end

  def row(CartLine, store) do
    cart = store |> then(&row(Cart, &1)) |> Ash.load!(:lines, as_system(store))
    about = %{name: "Mug", price: Amount.of("USD", 28)}
    {:ok, :ok} = Ash.transact(CartLine, fn -> Rows.hold!(cart, filled(store).id, 1, about) end)
    [line] = Ash.read!(CartLine, as_system(store))
    line
  end

  def row(Order, store), do: order(store)
  def row(FlowStep, %{site: site}), do: site.id |> Flow.steps() |> hd()

  def row(ToSend, store), do: Ash.get!(ToSend, order(store).id, as_system(store))

  def row(Shipment, store),
    do:
      parcel_row(Shipment, store, %{
        order_id: order(store).id,
        part: 1,
        packed_at: DateTime.utc_now()
      })

  def row(ShipmentLine, store) do
    parcel = row(Shipment, store)

    parcel_row(ShipmentLine, store, %{
      shipment_id: parcel.id,
      order_line_id: Ash.UUID.generate(),
      position: 0,
      name: "Mug",
      quantity: 1
    })
  end

  def row(Return, store) do
    nothing = Money.new(:USD, 0)

    parcel_row(Return, store, %{
      order_id: order(store).id,
      reason: "mistake",
      reason_label: "Ordered by mistake",
      wants: :money,
      asked_wants: :money,
      way_back: "label",
      asked_way: "label",
      asked_by: :buyer,
      items: nothing,
      delivery_back: nothing
    })
  end

  def row(ReturnLine, store) do
    parcel_row(ReturnLine, store, %{
      return_id: row(Return, store).id,
      order_line_id: Ash.UUID.generate(),
      position: 0,
      name: "Mug",
      quantity: 1,
      bought: 1,
      amount: Money.new(:USD, 0)
    })
  end

  def row(CreditNote, store) do
    parcel_row(CreditNote, store, %{
      order_id: order(store).id,
      number: "CN-#{System.unique_integer([:positive])}",
      amount: Money.new(:USD, 1),
      kind: :money
    })
  end

  def row(ReasonRow, store) do
    parcel_row(ReasonRow, store, %{
      key: "own:#{System.unique_integer([:positive])}",
      label: "It is chipped",
      own: true
    })
  end

  def row(TrackingEvent, store) do
    about = %{shipment_id: row(Shipment, store).id, kind: :packed, by: :person, key: "one"}
    parcel_row(TrackingEvent, store, Map.put(about, :at, DateTime.utc_now()))
  end

  def row(OrderLine, store) do
    %{lines: [line]} = Ash.load!(order(store), :lines, as_system(store))
    line
  end

  def row(OrderEvent, store) do
    %{events: [event | _more]} = Ash.load!(order(store), :events, as_system(store))
    event
  end

  def row(Segment, store), do: segment(store)

  def row(SegmentMember, store) do
    member = Map.put(of(store), :segment_id, segment(store).id)
    Factory.create!(store, SegmentMember, member, action: :system_join)
  end

  def row(Shelf, store), do: Ash.get!(Shelf, part(store, :variants).id, as_system(store))
  def row(Location, %{site: site}), do: Places.main(site.id)

  def row(StockLevel, store) do
    shelf = filled(store)
    [level] = Ash.load!(shelf, :levels, as_system(store)).levels
    level
  end

  def row(StockMove, store), do: stock_row(StockMove, filled(store), store)
  def row(StockMark, store), do: stock_row(StockMark, filled(store), store)

  def row(Hold, %{site: site} = store) do
    %{id: id} = filled(store)

    {:ok, hold} =
      Stock.hold([%{variant_id: id, quantity: 1}], site.id, cart: Ecto.UUID.generate())

    hold
  end

  def row(HoldLine, store) do
    [line] =
      store |> then(&row(Hold, &1)) |> Ash.load!(:lines, as_system(store)) |> Map.get(:lines)

    line
  end

  def row(Batch, store) do
    line = %{variant_id: filled(store).id, quantity: 2}
    MishkaCommerce.expect_batch!(%{name: "Firing", lines: [line]}, as_system(store))
  end

  def row(BatchLine, store), do: hd(row(Batch, store).lines)

  def row(Mailbox, store), do: Mailboxes.open(Factory.unique("ana@example"), store.site.id)

  def row(BackInStockRequest, store) do
    %{id: id} = part(store, :variants)
    email = "#{Factory.unique("ana")}@example.com"

    Ash.Seed.seed!(
      BackInStockRequest,
      %{
        variant_id: id,
        email: email,
        mailbox_id: row(Mailbox, store).id,
        key: Factory.unique("key"),
        site_id: store.site.id
      },
      tenant: store.site.id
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

  def row(SearchTerm, store) do
    counted = %{term: "mug", day: Date.utc_today(), count: 1, found: 0}
    Factory.create!(store, SearchTerm, counted, action: :system_count)
  end

  def row(VisitDay, store) do
    counted = %{kind: "shop", language: "en", currency: "USD", day: Date.utc_today(), count: 1}
    Factory.create!(store, VisitDay, counted, action: :system_count)
  end

  def row(DayTotal, store) do
    order(store)
    [day] = Ash.read!(DayTotal, as_system(store))
    day
  end

  def row(HourTotal, store) do
    order(store)
    [hour] = Ash.read!(HourTotal, as_system(store))
    hour
  end

  def row(PluginDay, store) do
    counted = %{plugin: "test_shop.points", event: "commerce:order:paid", count: 1, took_us: 9}
    more = %{day: Date.utc_today(), last_at: DateTime.utc_now(), failure: ""}
    Factory.create!(store, PluginDay, Map.merge(counted, more), action: :system_count)
  end

  def row(PluginSettings, store) do
    Test.plug_in(store, MyShop.Rewards)
    Factory.create!(store, PluginSettings, %{plugin: "my_shop.rewards", values: %{"rate" => 9}})
  end

  def row(ApiKey, store) do
    key = %{name: Factory.unique("Till"), rights: ["orders:read"]}
    Factory.create!(store, ApiKey, key, actor: Test.actor(store, :owner))
  end

  def row(Happening, store) do
    about = %{event: "order.paid", record_id: Ash.UUID.generate()}
    Factory.create!(store, Happening, about, action: :system_note)
  end

  def row(Webhook, store) do
    url = "https://#{MishkaCommerce.TestHosts.new()}/in"
    Factory.create!(store, Webhook, %{secret_url: url, events: ["order.paid"]})
  end

  def row(WebhookDelivery, store) do
    about = %{
      webhook_id: row(Webhook, store).id,
      event: "order.paid",
      record_id: Ash.UUID.generate()
    }

    Factory.create!(store, WebhookDelivery, about, action: :system_open)
  end

  def row(ProductFeed, store),
    do: Factory.create!(store, ProductFeed, %{key: "plain"}, action: :system_open)

  def row(FeedPart, store) do
    part = %{feed_id: row(ProductFeed, store).id, version: Ash.UUID.generate(), place: 0}
    Factory.create!(store, FeedPart, Map.put(part, :body, "x"), action: :system_write)
  end

  def row(Field, store),
    do: Factory.create!(store, Field, %{record: :collection, name: "Glaze"}, action: :add)

  def row(Rule, store) do
    rule = %{name: "Hold", event: "order.paid", steps: [%{"field" => "hold"}]}
    Factory.create!(store, Rule, rule, action: :add)
  end

  def row(RuleRun, store) do
    rule = row(Rule, store)

    heard = %{
      rule_id: rule.id,
      event: rule.event,
      subject: :order,
      record_id: Ash.UUIDv7.generate(),
      heard: "order.paid:one",
      steps: rule.steps
    }

    Factory.create!(store, RuleRun, heard, action: :system_open)
  end

  def row(RecordType, store) do
    type = %{name: "Size chart", fields: [%{name: "Notes", kind: "text"}]}
    Factory.create!(store, RecordType, type, action: :add)
  end

  def row(TypeRecord, store) do
    record = %{type_id: row(RecordType, store).id, name: "Mugs"}
    Factory.create!(store, TypeRecord, record, action: :add)
  end

  def row(CartReminder, %{site: %{id: id}} = store) do
    facts = %{
      cart_id: row(Cart, store).id,
      nth: 1,
      email: "cart1",
      by: :rule,
      key: "k",
      site_id: id
    }

    Ash.Seed.seed!(CartReminder, facts, tenant: id)
  end

  def row(resource, %{site: %{id: id}}) do
    now = DateTime.utc_now()
    Ash.Seed.seed!(resource, Map.put(seeded(resource, now), :site_id, id), tenant: id)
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

  defp stock_row(resource, %{id: id}, store) do
    [row | _others] =
      resource |> Ash.read!(as_system(store)) |> Enum.filter(&(&1.variant_id == id))

    row
  end

  defp filled(store) do
    shelf = row(Shelf, store)
    MishkaCommerce.change_stock!(shelf, %{units: 3, kind: :start}, as_system(store))
  end

  defp parcel_row(resource, %{site: %{id: id}}, facts),
    do: Ash.Seed.seed!(resource, Map.put(facts, :site_id, id), tenant: id)

  defp as_system(%{site: %{id: site_id}}), do: [tenant: site_id, authorize?: false]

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

  defp order(%{site: site, profile: profile}) do
    one = Amount.of(profile.currency, 1)
    costs = %{quantity: 1, unit: one, total: one}
    line = Map.merge(costs, %{reference: "one", name: "Glaze book", delivered: false})

    {:ok, snapshot} =
      Snapshot.builder(%{
        currency: profile.currency,
        email: "mara@example.com",
        lines: [line],
        items: one,
        total: one
      })

    {:ok, order} = Placing.by_hand(Ash.UUIDv7.generate(), snapshot, tenant: site.id)
    order
  end

  # Written only from a provider's word, which `test/mishka_commerce/pay` proves.
  defp seeded(Mail.EmailTemplate, _now), do: %{email: "confirm", on: true}

  defp seeded(Mail.Letter, _now),
    do: %{email: "confirm", once: "one", channel: "email", language: "en", key: "k", words: %{}}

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
      total: Money.new(:USD, 1)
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
