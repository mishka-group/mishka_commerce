# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Body do
  @moduledoc """
  The body of a call to a webhook, made as it is sent (`MishkaCommerce.Extend.Sending`):

      {
        "id": "0199…",              the call, the same in each try
        "type": "order.paid",
        "created": "2026-05-02T10:15:00Z",
        "store": "0198…",
        "test": false,
        "moment": {"step": "shipped", "from": "packed", "state": "open", …},
        "data": {"type": "order", "id": "0199…", "attributes": {"number": "KC-10482", …}}
      }

  `data` is the record as it is while the call leaves, `moment` what was so when it happened: a call that is tried again a day later
  still says which step it was about.

  What is told of a record is named here and nothing else ever goes out: of an order its facts
  (`MishkaCommerce.Orders.Facts`), which have no name, no address and no email in them. A record that was deleted since
  has its `id` and `attributes: null`. All of it is plain JSON, whatever a fact is kept as. Who needs more asks the API for the record by its `id`.
  """

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Carts.Cart
  alias MishkaCommerce.Catalogue.{Product, Variant}
  alias MishkaCommerce.Extend.{Outward, WebhookDelivery}
  alias MishkaCommerce.Orders.{Facts, Order}
  alias MishkaCommerce.Stock.Shelf

  @hidden [:__struct__, :site_id]
  @product [:status, :kind, :type, :tags, :sold_out]

  @doc "The body of `delivery`."
  @spec of(WebhookDelivery.t()) :: map()
  def of(%{test: true, event: event} = delivery),
    do: envelope(delivery, about(example(Outward.carries(event))))

  def of(%{event: event, record_id: id, site_id: site_id} = delivery) do
    sort = Outward.carries(event)
    envelope(delivery, about({sort, id, attributes(sort, id, site_id)}))
  end

  @doc "A body with made-up values, for the page that shows what an event sends."
  @spec sample(String.t(), String.t()) :: map()
  def sample(event, site_id) do
    of(%WebhookDelivery{
      id: "0199d2c4-7a10-7c55-9d3e-0a1b2c3d4e5f",
      event: event,
      site_id: site_id,
      test: true,
      inserted_at: ~U[2026-05-02 10:15:00Z]
    })
  end

  defp envelope(delivery, data) do
    %{
      id: delivery.id,
      type: delivery.event,
      created: DateTime.to_iso8601(delivery.happened_at || delivery.inserted_at),
      store: delivery.site_id,
      test: delivery.test,
      moment: delivery.facts,
      data: data
    }
  end

  defp about({sort, id, attributes}),
    do: %{type: sort, id: id, attributes: attributes && plain(attributes)}

  defp attributes("order", id, site_id) do
    with %{} = order <- read(Order, id, site_id), do: order |> Facts.of() |> Map.delete(:id)
  end

  defp attributes("product", id, site_id) do
    language = site_id |> Languages.site() |> hd()

    with %{} = product <- read(Product, id, site_id, name_in: %{language: language}) do
      product
      |> Map.take(@product)
      |> Map.merge(%{name: product.name_in, price_from: product.price_from})
    end
  end

  defp attributes("variant", id, site_id) do
    with %{} = variant <- read(Variant, id, site_id) do
      shelf = read(Shelf, id, site_id, [:on_shelf, :to_sell])

      variant
      |> Map.take([:product_id, :sku, :barcode, :price])
      |> Map.merge(%{on_hand: shelf && shelf.on_shelf, available: shelf && shelf.to_sell})
    end
  end

  defp attributes("cart", id, site_id) do
    with %{} = cart <- read(Cart, id, site_id),
         do:
           Map.take(cart, [
             :stage,
             :units,
             :goods_worth,
             :language,
             :left_at,
             :won_at,
             :won_order_id
           ])
  end

  defp read(resource, id, site_id, load \\ []) do
    Ash.get!(resource, id, tenant: site_id, authorize?: false, error?: false, load: load)
  end

  defp plain(%Money{currency: currency} = money),
    do: %{amount: Amount.plain(money), currency: currency}

  defp plain(%DateTime{} = at), do: DateTime.to_iso8601(at)
  defp plain(%Date{} = day), do: Date.to_iso8601(day)
  defp plain(%Decimal{} = number), do: Decimal.to_string(number, :normal)

  defp plain(%struct{}) when struct in [Ash.NotLoaded, Ash.ForbiddenField], do: nil

  defp plain(%{} = facts),
    do: facts |> Map.drop(@hidden) |> Map.new(fn {name, value} -> {name, plain(value)} end)

  defp plain(values) when is_list(values), do: Enum.map(values, &plain/1)
  defp plain(value) when is_binary(value) or is_number(value) or is_atom(value), do: value
  defp plain(_another), do: nil

  defp example("order") do
    {"order", "0199d2c4-6f31-7b02-8c11-5e6f7a8b9c0d",
     %{
       number: "TEST-1001",
       test: true,
       currency: "USD",
       country: "US",
       items: Amount.of("USD", 42),
       delivery_price: Amount.of("USD", 5),
       tax_total: Amount.of("USD", 0),
       discount: Amount.of("USD", 0),
       credit: Amount.of("USD", 0),
       total: Amount.of("USD", 47),
       payment_state: :paid,
       paid: Amount.of("USD", 47),
       refunded: Amount.of("USD", 0),
       state: :open,
       step: "paid",
       placed_at: ~U[2026-05-02 10:14:00Z],
       lines: [
         %{
           reference: "1",
           sku: "TEST-MUG",
           kind: "goods",
           quantity: 2,
           total: Amount.of("USD", 42)
         }
       ]
     }}
  end

  defp example("product") do
    {"product", "0199d2c4-6f31-7b02-8c11-5e6f7a8b9c0e",
     %{
       name: "A test product",
       status: :live,
       kind: "goods",
       type: nil,
       tags: ["test"],
       sold_out: false,
       price_from: Amount.of("USD", Decimal.new("21.00"))
     }}
  end

  defp example("cart") do
    {"cart", "0199d2c4-6f31-7b02-8c11-5e6f7a8b9c10",
     %{
       stage: :delivery,
       units: 2,
       goods_worth: Amount.of("USD", 42),
       language: "en",
       left_at: ~U[2026-05-02 09:40:00Z],
       won_at: nil,
       won_order_id: nil
     }}
  end

  defp example(sort) do
    {sort, "0199d2c4-6f31-7b02-8c11-5e6f7a8b9c0f",
     %{
       product_id: "0199d2c4-6f31-7b02-8c11-5e6f7a8b9c0e",
       sku: "TEST-MUG",
       barcode: nil,
       price: Amount.of("USD", Decimal.new("21.00")),
       on_hand: 3,
       available: 2
     }}
  end
end
