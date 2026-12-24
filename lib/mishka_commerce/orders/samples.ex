# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Samples do
  @moduledoc """
  The orders of a sample store (`MishkaCommerce.Dev.Samples`), each at the step of the design, with its lines, its history and the attempt
  that paid it.

  An order of the past was placed by nobody here: its rows are written as they would be after that, with times in the past, and
  what an order takes (stock, a use of a code) is in the samples of those areas. The payment of each is written by
  `MishkaCommerce.Pay.Samples`, for the id `MishkaCommerce.Pay.Samples.order_id/2` gives. The next order of the store has the number
  after the last of these. The totals of those days are counted from them at the end.

  A young order reached its steps faster than the store usually does, so that none of its times is still to come.

  Kiln picks its orders before it packs them. No plugin of a warehouse is there to bring that step, so it is one of the store's own.
  """

  require Ash.Query

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.Customer
  alias MishkaCommerce.Catalogue.{Look, Variant}
  alias MishkaCommerce.Delivery.{ParcelSamples, PickupPoint, ShippingZone}
  alias MishkaCommerce.Dev.{Sample, Samples}
  alias MishkaCommerce.Helpers.{Days, Shapes}
  alias MishkaCommerce.Numbers.Rebuilding
  alias MishkaCommerce.Orders.{Flow, FlowStep, Order, OrderEvent, OrderLine}
  alias MishkaCommerce.Orders.Helpers.Path
  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.{Checkout, Payment}
  alias MishkaCommerce.Store.StoreProfile

  @picked %{name: "Picked", who: "warehouse", target_hours: 4, after: "paid"}
  @hours %{
    "kiln" => %{
      "paid" => 0.1,
      "picked" => 5.5,
      "packed" => 19,
      "shipped" => 30,
      "delivered" => 82
    },
    "matcha" => %{"paid" => 0.6, "packed" => 14, "shipped" => 9, "delivered" => 38},
    "dar" => %{"paid" => 1.6, "packed" => 6, "shipped" => 21, "delivered" => 26}
  }
  @reached %{
    "none" => "placed",
    "new" => "paid",
    "hold" => "paid",
    "packed" => "packed",
    "part" => "packed",
    "shipped" => "shipped",
    "delivered" => "delivered",
    "returned" => "delivered"
  }
  @money %{
    "paid" => :paid,
    "disputed" => :paid,
    "part" => :part_paid,
    "pending" => :awaiting,
    "cod" => :on_delivery,
    "failed" => :failed,
    "partial" => :partly_refunded,
    "refunded" => :refunded
  }
  @attempts %{"pending" => :waiting, "part" => :waiting, "cod" => :waiting, "failed" => :closed}
  @came [:paid, :partly_refunded, :refunded, :part_paid]
  @amounts ~w(items discount delivery_price tax_total total refunded)

  @doc "Writes the orders the store has not yet, and the times its steps take."
  @spec run(Sample.t()) :: Samples.filled()
  def run(%Sample{site_id: site_id, store: %{key: key}} = sample) do
    scope = [tenant: site_id, actor: sample.actor]
    profile = Ash.read_one!(StoreProfile, tenant: site_id, authorize?: false)
    if not Ash.exists?(Order, tenant: site_id, authorize?: false), do: own_steps(key, scope)

    world = %{
      sample: sample,
      profile: profile,
      steps: Flow.steps(site_id),
      customers: by(Customer, site_id, &to_string(&1.email), :main_address),
      variants:
        by(Variant, site_id, & &1.sku, [
          :look,
          options_label: %{language: hd(sample.store.languages)},
          name_in: %{language: hd(sample.store.languages)}
        ]),
      zones: by(ShippingZone, site_id, & &1.name),
      points: by(PickupPoint, site_id, & &1.name)
    }

    filled = Samples.fill(sample, "orders", Order, {"number", :number}, &order(&1, world))

    if filled.made > 0 do
      counted(profile, Samples.rows(sample, "orders"))
      measured(site_id)
      totalled(sample, profile.time_zone)
    end

    filled
  end

  defp totalled(%{site_id: site_id, now: now} = sample, zone) do
    oldest =
      sample |> Samples.rows("orders") |> Enum.map(& &1["placed_minutes_ago"]) |> Enum.max()

    from = sample |> Samples.ago(oldest, :minute) |> Days.day(zone)
    Rebuilding.rebuild(site_id, from, Days.day(now, zone))
  end

  defp own_steps("kiln", scope), do: MishkaCommerce.add_flow_step!(@picked, scope)
  defp own_steps(_others, _scope), do: :ok

  defp by(resource, site_id, key, load \\ []) do
    resource
    |> Ash.Query.load(load)
    |> Ash.read!(tenant: site_id, authorize?: false, page: false)
    |> Map.new(&{key.(&1), &1})
  end

  defp order(%{"number" => number} = row, %{sample: sample} = world) do
    placed = Samples.ago(sample, row["placed_minutes_ago"], :minute)
    way = way(row, placed, world)
    {last, at} = List.last(way)

    order =
      world
      |> bought(row, placed)
      |> Map.merge(stands(row, last, at, way, sample.store.currency))
      |> Map.merge(%{
        id: Pay.Samples.order_id(sample.site_id, number),
        site_id: sample.site_id,
        number: number
      })
      |> seeded(Order)

    lines(row, order, world)
    attempt(row, order)
    history(row, order, way, sample)
    ParcelSamples.of(order, way, row, sample)
  end

  defp way(row, placed, %{steps: steps, sample: %{store: %{key: key}, now: now}}) do
    at = Enum.find_index(steps, &(&1.key == Map.fetch!(@reached, row["fulfilment"])))

    reached =
      for step <- Enum.take(steps, at + 1), do: Map.put(step, :stage, Path.stage(steps, step.key))

    seconds =
      Enum.map(reached, &round(3600 * Map.get(@hours[key], String.downcase(&1.label), 0)))

    spent = Enum.scan(seconds, &+/2)
    pace = min(1.0, DateTime.diff(now, placed) * 0.8 / max(List.last(spent), 1))
    Enum.zip_with(reached, spent, &{&1, DateTime.add(placed, round(&2 * pace))})
  end

  defp stands(%{"payment" => payment} = row, last, at, way, currency) do
    done? = last.key == "delivered"

    %{
      step_id: last.id,
      step_key: last.key,
      step_since: at,
      state: state(row, done?),
      done_at: if(done?, do: at),
      stage: last.stage,
      units: Enum.sum_by(row["lines"], & &1["quantity"]),
      disputed: payment == "disputed",
      hold_reason: row["hold_reason"],
      held_for: held_for(row),
      held_at: if(row["fulfilment"] == "hold", do: at),
      ended_at: if(row["canceled"], do: DateTime.add(at, 20, :minute))
    }
    |> Map.merge(came(Map.fetch!(@money, payment), row, way, currency))
  end

  defp came(money, row, way, currency) when money in @came do
    %{
      payment_state: money,
      paid: Amount.of(currency, row["paid"] || row["total"]),
      paid_at: if(money != :part_paid, do: when_paid(way)),
      sold_at: when_paid(way),
      risk: risk(row)
    }
  end

  defp came(money, _row, _way, currency),
    do: %{
      payment_state: money,
      paid: Amount.of(currency, 0),
      paid_at: nil,
      sold_at: nil,
      risk: nil
    }

  defp risk(row), do: row |> Pay.Samples.risk() |> String.to_existing_atom()

  defp held_for(%{"fulfilment" => "hold", "hold_reason" => nil}), do: :risk
  defp held_for(%{"fulfilment" => "hold"}), do: :person
  defp held_for(_goes_on), do: nil

  defp state(%{"canceled" => true}, _done?), do: :ended
  defp state(%{"fulfilment" => "hold"}, _done?), do: :on_hold
  defp state(_row, true), do: :done
  defp state(_row, false), do: :open

  defp when_paid([_placed, {_paid, at} | _later]), do: at
  defp when_paid([{_placed, at}]), do: at

  defp bought(%{profile: profile, sample: %{store: store}} = world, row, placed) do
    customer = world.customers[row["buyer"]]

    %{
      test: row["test"],
      customer_id: if(customer && not row["test"], do: customer.id),
      named: customer != nil and customer.user_id != nil and not row["test"],
      email: row["buyer"],
      customer_name: customer && customer.name,
      language: hd(store.languages),
      tax_included: taxed_inside?(store),
      credit: Amount.of(store.currency, 0),
      ship_to: goes_to(customer, profile),
      delivery: delivery(row, world),
      discount_code: row["coupon"],
      payment_way: way_to_pay(row["method"]),
      placed_at: placed
    }
    |> Map.merge(
      Map.new(@amounts, &{String.to_existing_atom(&1), Amount.of(store.currency, row[&1])})
    )
  end

  defp taxed_inside?(%{key: key}),
    do: key |> Samples.rows("store") |> Map.fetch!("tax_in_prices")

  defp goes_to(%{main_address: %{} = address, name: name}, _profile) do
    address
    |> Map.take([:line1, :line2, :city, :region, :postcode, :country, :phone])
    |> Map.put(:name, name)
    |> Shapes.to_data()
  end

  defp goes_to(_no_address, %{home_country: country}), do: %{"country" => country}

  defp delivery(%{"pickup" => name, "delivery_price" => price}, %{points: points} = world) do
    %{id: id, address: address, hours: hours} = Map.fetch!(points, name)

    %{
      "key" => "pickup:" <> id,
      "kind" => "pickup",
      "name" => name,
      "price" => kept(price, world),
      "pickup_point_id" => id,
      "pickup" => %{"name" => name, "address" => address, "hours" => hours}
    }
  end

  defp delivery(%{"rate" => key}, %{sample: sample, zones: zones} = world) do
    {zone, rate} =
      for(
        zone <- Samples.rows(sample, "delivery.zones"),
        rate <- zone["rates"],
        rate["key"] == key,
        do: {zone, rate}
      )
      |> hd()

    held = zones[zone["name"]]

    %{
      "key" => "rate:" <> key,
      "kind" => "rate",
      "name" => rate["name"],
      "price" => kept(rate["price"], world),
      "takes" => rate["takes"],
      "zone_id" => held && held.id,
      "zone_name" => zone["name"]
    }
  end

  defp kept(price, %{sample: %{store: %{currency: currency}}}),
    do: currency |> Amount.of(price) |> Amount.kept()

  defp way_to_pay("bank"), do: "offline:bank_transfer"
  defp way_to_pay("cod"), do: "offline:cash_on_delivery"
  defp way_to_pay("paypal"), do: "paypal:paypal"
  defp way_to_pay("konbini"), do: "stripe:konbini"
  defp way_to_pay(_card), do: "stripe:card"

  defp lines(%{"lines" => lines}, order, world) do
    currency = order.total.currency
    costs = Enum.map(lines, &Amount.of(currency, &1["total"]))
    off = Amount.share(order.discount, costs)
    tax = Amount.share(order.tax_total, costs)

    [lines, costs, off, tax]
    |> Enum.zip()
    |> Enum.with_index()
    |> Enum.each(fn {{line, cost, off, tax}, place} ->
      line
      |> sold(world.variants[line["sku"]], currency)
      |> Map.merge(%{
        order_id: order.id,
        site_id: order.site_id,
        position: place,
        placed_at: order.placed_at,
        reference: to_string(place + 1),
        discount: off,
        tax: tax,
        total: Money.sub!(cost, off)
      })
      |> seeded(OrderLine)
    end)
  end

  defp attempt(%{"payment" => payment}, %{id: id, site_id: site_id} = order) do
    paid_by =
      Payment
      |> Ash.Query.filter(order_id == ^id)
      |> Ash.read_one!(tenant: site_id, authorize?: false)

    seeded(
      %{
        site_id: site_id,
        cart_id: id,
        cart_version: "order",
        attempt: 1,
        way: order.payment_way,
        provider: order.payment_way |> String.split(":") |> hd(),
        key_set: if(order.test, do: :test, else: :live),
        total: order.total,
        by_hand: String.starts_with?(order.payment_way, "offline:"),
        state: Map.get(@attempts, payment, :settled),
        for_order_id: id,
        order_id: id,
        payment_id: paid_by && paid_by.id
      },
      Checkout
    )
  end

  defp sold(line, variant, currency) do
    %{
      sku: line["sku"],
      quantity: line["quantity"],
      unit: Amount.of(currency, line["unit_price"]),
      name: line["sku"]
    }
    |> Map.merge(of_variant(variant))
  end

  defp of_variant(nil), do: %{}

  defp of_variant(%{option_values: options} = variant) do
    %{
      name: variant.name_in,
      variant_name: variant.options_label,
      option_values: options,
      product_id: variant.product_id,
      variant_id: variant.id,
      look: Look.keep(variant.look),
      weight_grams: variant.weight_grams
    }
  end

  defp history(row, order, [{_placed, placed_at} | later] = way, sample) do
    told(order, :placed, :buyer, placed_at, %{step_key: "placed"})

    for {{step, at}, {before, since}} <- Enum.zip(later, way) do
      told(order, :step, by(step), at, %{
        step_key: step.key,
        from_step_key: before.key,
        waited_seconds: DateTime.diff(at, since),
        actor_id: if(by(step) == :person, do: sample.actor.id)
      })
    end

    if order.state == :ended do
      told(order, :cancelled, :person, order.ended_at, %{
        actor_id: sample.actor.id,
        step_key: order.step_key
      })
    end

    if order.state == :on_hold do
      by_risk? = order.held_for == :risk

      told(order, :hold, if(by_risk?, do: :system, else: :person), order.held_at, %{
        words: row["hold_reason"],
        actor_id: if(not by_risk?, do: sample.actor.id),
        step_key: order.step_key
      })
    end

    if order.sold_at, do: told(order, :money, :money, order.sold_at, money(order, order.paid, 0))

    if Money.positive?(order.refunded) do
      told(order, :money, :money, order.step_since, money(order, 0, order.refunded))
    end
  end

  defp money(%{total: %{currency: currency}} = order, more_paid, more_refunded) do
    [paid, back] =
      for amount <- [more_paid, more_refunded],
          do: if(amount == 0, do: Amount.of(currency, 0), else: amount)

    %{
      step_key: order.step_key,
      facts: %{
        "payment_state" => to_string(order.payment_state),
        "paid" => Amount.kept(order.paid),
        "refunded" => Amount.kept(back),
        "more_paid" => Amount.kept(paid),
        "more_refunded" => Amount.kept(back),
        "sales" => Amount.kept(Money.sub!(paid, back)),
        "back" => Amount.kept(back)
      }
    }
  end

  defp by(%{key: "paid"}), do: :money
  defp by(%{key: "delivered"}), do: :system
  defp by(_done_by_hand), do: :person

  defp told(order, kind, by, at, more) do
    %{
      order_id: order.id,
      site_id: order.site_id,
      kind: kind,
      by: by,
      at: at,
      age_seconds: DateTime.diff(at, order.placed_at),
      test: order.test
    }
    |> Map.merge(more)
    |> seeded(OrderEvent)
  end

  defp seeded(%{site_id: site_id} = row, resource),
    do: Ash.Seed.seed!(resource, row, tenant: site_id)

  defp counted(%{site_id: site_id} = profile, rows) do
    {tests, orders} = Enum.split_with(rows, & &1["test"])

    Ash.Seed.update!(
      profile,
      %{
        last_order_number: max(profile.last_order_number, highest(orders)),
        last_test_number: max(profile.last_test_number, highest(tests))
      },
      tenant: site_id
    )
  end

  defp highest(rows) do
    rows
    |> Enum.map(fn %{"number" => number} ->
      number
      |> String.split("-")
      |> List.last()
      |> String.trim_leading("T")
      |> String.to_integer()
    end)
    |> Enum.max(fn -> 0 end)
  end

  defp measured(site_id) do
    for step <- Ash.read!(FlowStep, tenant: site_id, authorize?: false, page: false),
        do: Ash.update!(step, %{}, action: :measure, tenant: site_id, authorize?: false)
  end
end
