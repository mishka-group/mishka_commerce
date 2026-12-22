# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Pieces.Samples do
  @moduledoc """
  The rows the tables' half of the pieces page draws, made in memory in the words of the design's three
  stores. A cell the edit grid saves, a step moved and a switch turned are kept in the page's own process
  (`change/3`), since the samples have no table.
  """

  alias Ash.DataLayer.Simple
  alias MishkaCommerce.Money

  @stores ["Kiln & Co.", "抹茶堂 Matcha-dō", "دار البن Dar Al-Bunn"]
  @looks ["cup", "bowl", "vase", "plate", "pot", "leaf"]
  @swatches ["#e2d6bf", "#c9d6c0", "#d9c3b0", "#cfd3dd", "#e8d9c9", "#d5cbb6"]
  @names [
    "Drip cone",
    "Speckled mug",
    "Tall vase",
    "Dinner plate",
    "Tea pot for two",
    "Ceremony bowl",
    "Milk jug",
    "Espresso cup",
    "Serving dish",
    "Bud vase",
    "Whisk stand",
    "Coffee tin"
  ]
  @people [
    {"Ana Ribeiro", "Lisbon"},
    {"Kenji Mori", "Kyoto"},
    {"Layla Haddad", "Dubai"},
    {"Tom Becker", "Berlin"},
    {"Priya Nair", "Kochi"}
  ]

  @doc "Answers a sample resource's read: `look` picks an empty or a failed list, `narrow` the filters."
  @spec answer(Ash.Query.t(), module(), atom(), (map(), Ash.Query.t() -> boolean())) ::
          Ash.Query.t()
  def answer(query, resource, kind, narrow \\ fn _row, _query -> true end) do
    case Ash.Query.get_argument(query, :look) do
      "error" ->
        Ash.Query.add_error(query, field: :look, message: "the sample that cannot be read")

      "empty" ->
        Simple.set_data(query, [])

      _rows ->
        rows = for row <- rows(kind), narrow.(row, query), do: struct(resource, row)
        Simple.set_data(query, rows)
    end
  end

  @doc "Keeps `values` for the sample `id` of `kind`, for as long as the page is open."
  @spec change(atom(), String.t(), map()) :: :ok
  def change(kind, id, values) do
    changed = kind |> changes() |> Map.update(id, values, &Map.merge(&1, values))
    Process.put({__MODULE__, kind}, changed)
    :ok
  end

  defp changes(kind), do: Process.get({__MODULE__, kind}, %{})

  @doc "The rows of `kind`, with what the page changed."
  @spec rows(atom()) :: [map()]
  def rows(kind) do
    changes = changes(kind)
    kind |> made() |> Enum.map(&Map.merge(&1, Map.get(changes, &1.id, %{})))
  end

  @doc "The sample `id` of `kind` as a record of `resource`, as it stands now."
  @spec record(module(), atom(), String.t()) :: struct()
  def record(resource, kind, id),
    do: struct(resource, Enum.find(rows(kind), &(&1.id == id)))

  defp made(:products) do
    for {name, index} <- Enum.with_index(@names) do
      %{
        id: "product-#{index}",
        name: name,
        sku: "KC-#{100 + index}",
        line: "Ceramics · #{rem(index, 4) + 1} variants",
        icon: at(@looks, index),
        swatch: at(@swatches, index),
        state: at([:live, :live, :draft, :hidden, :live], index),
        price: money(1800 + index * 350),
        on_shelf: at([24, 3, 0, 61], index),
        sold: for(week <- 1..7, do: rem(index * 3 + week * 5, 11) + 1),
        store: at(@stores, index)
      }
    end
  end

  defp made(:orders) do
    for index <- 0..27 do
      {name, city} = at(@people, index)

      %{
        id: "order-#{1042 - index}",
        name: "#KC-#{1042 - index}",
        age: "#{index + 1} h ago",
        buyer: name,
        city: city,
        items: "#{rem(index, 3) + 1} × #{at(@names, index)}",
        total: money(8400 + index * 130),
        payment: at([:paid, :paid, :waiting, :failed], index),
        delivery: at([:to_ship, :sent, :to_ship, :delivered], index),
        lane: at(["pack", "send", "pickup"], index),
        store: at(@stores, index)
      }
    end
  end

  defp made(:mails) do
    for {{group, name, note}, index} <-
          Enum.with_index([
            {"orders", "Thank you for your order", "At once, when an order is placed"},
            {"orders", "Your parcel is on its way", "When a parcel is handed over"},
            {"orders", "Your money is on its way back", "When a refund is made"},
            {"carts", "You left something behind", "2 hours after a cart is left"},
            {"carts", "Still thinking?", "A day after the first reminder"},
            {"team", "A product is running low", "When it falls under its number"}
          ]) do
      %{
        id: "mail-#{index}",
        name: name,
        note: note,
        group: group,
        sent: 120 - index * 17,
        on: index != 4
      }
    end
  end

  defp made(:events) do
    for {{icon, tone, kind, title}, index} <-
          Enum.with_index([
            {"cart", :ok, "Orders", "Order #KC-1042 was placed by Ana Ribeiro"},
            {"card", :info, "Payments", "$84.00 was paid by card"},
            {"box", :warn, "Stock", "Speckled mug is down to 3"},
            {"warn", :bad, "Payments", "A card was refused by the bank"},
            {"truck", :blue, "Deliveries", "Parcel 7781 was handed to the courier"},
            {"user", :mute, "Customers", "Kenji Mori made an account"}
          ]) do
      %{
        id: "event-#{index}",
        name: title,
        icon: icon,
        tone: tone,
        kind: kind,
        place: index,
        at: "12:0#{9 - index}:14"
      }
    end
  end

  defp made(:steps) do
    steps = [
      {"Placed", "cart", "The customer", "At once", nil},
      {"Paid", "card", "The bank", "Within 15 minutes", "3 orders wait"},
      {"Packed", "box", "The packing desk", "Within a day", "12 orders wait"},
      {"Sent", "truck", "The courier", "Same day", "5 orders wait"},
      {"Delivered", "checkc", "The courier", "2 to 5 days", nil}
    ]

    :steps
    |> order(length(steps))
    |> Enum.with_index()
    |> Enum.map(fn {step, place} ->
      {name, icon, who, target, waiting} = Enum.at(steps, step)

      %{
        id: "step-#{step}",
        name: name,
        icon: icon,
        who: who,
        target: target,
        waiting: waiting,
        place: place
      }
    end)
  end

  defp made(:parcels) do
    [
      %{
        id: "parcel-1",
        name: "Parcel 7781",
        stops: [
          %{label: "Packed", note: "Packing desk", at: "Mon 09:12", state: :done},
          %{label: "With the courier", note: "Porto", at: "Mon 15:40", state: :done},
          %{label: "On its way", note: "Madrid", at: "Tue 08:05", state: :now},
          %{label: "Out for delivery", note: "Lisbon", at: nil, state: :later},
          %{label: "Delivered", note: nil, at: nil, state: :later}
        ]
      }
    ]
  end

  defp made(:cards) do
    for {card, index} <-
          Enum.with_index([
            :collection,
            :provider,
            :provider_off,
            :plugin,
            :zone,
            :zone_empty,
            :carrier,
            :store
          ]) do
      %{
        id: "card-#{card}",
        name: to_string(card),
        card: card,
        place: index,
        on: card != :provider_off
      }
    end
  end

  @doc "Moves the step `id` to the place `to`."
  @spec move(String.t(), non_neg_integer()) :: :ok
  def move("step-" <> step, to) do
    step = String.to_integer(step)
    order = :steps |> order(5) |> List.delete(step) |> List.insert_at(to, step)
    Process.put({__MODULE__, :order}, order)
    :ok
  end

  defp order(:steps, count), do: Process.get({__MODULE__, :order}, Enum.to_list(0..(count - 1)))

  @doc "An amount of the sample store, in cents."
  @spec money(integer()) :: Money.t()
  def money(minor) do
    {:ok, money} = Money.new(minor, "USD")
    money
  end

  defp at(list, index), do: Enum.at(list, rem(index, length(list)))
end
