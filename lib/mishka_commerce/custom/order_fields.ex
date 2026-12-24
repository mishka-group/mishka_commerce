# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.OrderFields do
  @moduledoc """
  What the "if" of a rule about an order can look at, and the Ash expression over an order each comes to: the built-in ones, the
  custom fields of an order, and the plugins' (`MishkaCommerce.Plugin.RulePart`).

  | Field | Fits an order |
  |---|---|
  | `total` | whose total is `under` or `over` the amount |
  | `way` | paid, or to be paid, by that way |
  | `tagged` | with a product that has the tag now |
  | `collection` | with a product somebody put in the collection by hand, or a rule of it holds |
  | `first_order` | whose buyer has no order before it |
  | `buyer_tag` | whose buyer has the tag |
  | `buyer_orders` | whose buyer has `under` or `over` so many orders with this one, without test and cancelled ones |
  | `on_the_road` | that was, or is, so many days with the courier |
  | `country` | that goes there |
  | `custom.vat_number` | what a custom field asks (`MishkaCommerce.Custom.FieldConditions`) |
  """

  @behaviour MishkaCommerce.Conditions

  use Gettext, backend: MishkaCmsCore.Gettext

  import Ash.Expr

  alias MishkaCommerce.{Amount, Conditions, Plugins}
  alias MishkaCommerce.Catalogue.{Collections, Product}
  alias MishkaCommerce.Catalogue.Helpers.Stores
  alias MishkaCommerce.Conditions.Condition
  alias MishkaCommerce.Custom.{FieldConditions, RuleParts}
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Pay.WayInfo
  alias MishkaCommerce.Plugin.{PayWay, RulePart}
  alias MishkaCommerceWeb.FieldTypes.Countries
  alias MishkaPay.Money, as: PayMoney

  @built_in ~w(total way tagged collection first_order buyer_tag buyer_orders on_the_road country)
  @most 999

  @impl true
  def all(site_id) do
    currency = currency(site_id)

    [
      %{
        key: "total",
        label: gettext("Order total"),
        kind: :money,
        currency: currency,
        min: Amount.least(currency),
        ops: over_or_under(),
        icon: "coin"
      },
      %{
        key: "way",
        label: gettext("Way to pay"),
        kind: :choice,
        choices: ways(site_id),
        ops: same_or_not(),
        icon: "card"
      },
      %{
        key: "tagged",
        label: gettext("Tag of a product in it"),
        kind: :text,
        ops: [{gettext("is"), "has"}],
        icon: "tag"
      },
      %{
        key: "collection",
        label: gettext("Collection of a product in it"),
        kind: :choice,
        choices: Collections.names(site_id),
        ops: [{gettext("is"), "in"}],
        icon: "folder"
      },
      %{
        key: "first_order",
        needs: :customer,
        label: gettext("The buyer has no order yet"),
        kind: :none,
        icon: "user"
      },
      %{
        key: "buyer_tag",
        needs: :customer,
        label: gettext("Tag of the buyer"),
        kind: :text,
        ops: [{gettext("is"), "has"}, {gettext("is not"), "not"}],
        icon: "tag"
      },
      %{
        key: "buyer_orders",
        needs: :customer,
        label: gettext("Orders of the buyer"),
        kind: :number,
        min: 0,
        max: @most,
        ops: over_or_under(),
        icon: "receipt"
      },
      %{
        key: "on_the_road",
        label: gettext("Days on the road"),
        kind: :number,
        min: 0,
        max: @most,
        unit: gettext("days"),
        ops: [{gettext("is over"), "over"}],
        icon: "truck"
      },
      %{
        key: "country",
        label: gettext("Delivery country"),
        kind: :choice,
        choices: Enum.map(Countries.codes(), &{Countries.name(&1), &1}),
        ops: same_or_not(),
        icon: "globe"
      }
      | FieldConditions.all([:order], site_id) ++ RuleParts.conditions(:order, site_id)
    ]
    |> Enum.reject(&match?(%{kind: :choice, choices: []}, &1))
  end

  defp over_or_under, do: [{gettext("is over"), "over"}, {gettext("is under"), "under"}]
  defp same_or_not, do: [{gettext("is"), "is"}, {gettext("is not"), "not"}]

  defp currency(nil), do: "USD"
  defp currency(site_id), do: Stores.currencies([site_id])[site_id]

  defp ways(nil), do: []

  defp ways(site_id),
    do: for(way <- Plugins.infos(PayWay, site_id), do: {way.label, WayInfo.key(way)})

  @impl true
  def holds(%{"field" => "total", "op" => op, "value" => value}, _site_id)
      when op in ["under", "over"] do
    case Amount.held(value) do
      nil -> expr(false)
      %Money{currency: currency} = amount -> total(op, PayMoney.to_minor(amount), "#{currency}")
    end
  end

  def holds(%{"field" => "way", "op" => op, "value" => way}, _site_id) when is_binary(way),
    do: turned(op, expr(not is_nil(payment_way) and payment_way == ^way))

  def holds(%{"field" => "tagged", "value" => tag}, _site_id) when is_binary(tag) do
    expr(
      exists(
        lines,
        exists(
          Product,
          id == parent(product_id) and site_id == parent(site_id) and
            is_tagged(tag: ^tag)
        )
      )
    )
  end

  def holds(%{"field" => "collection", "value" => id}, site_id) when is_binary(id) do
    in_it = Collections.in_one(id, site_id)

    expr(
      exists(
        lines,
        exists(Product, id == parent(product_id) and site_id == parent(site_id) and ^in_it)
      )
    )
  end

  def holds(%{"field" => "first_order"}, _site_id) do
    expr(
      not is_nil(customer_id) and
        not exists(
          Order,
          site_id == parent(site_id) and customer_id == parent(customer_id) and id != parent(id) and
            placed_at < parent(placed_at) and not test and state != :ended
        )
    )
  end

  def holds(%{"field" => "buyer_tag", "op" => op, "value" => tag}, _site_id)
      when op in ["has", "not"] and is_binary(tag),
      do: turned(op, expr(exists(customer, is_tagged(tag: ^tag))))

  def holds(%{"field" => "buyer_orders", "op" => op, "value" => value}, _site_id) do
    case {op, Condition.number(%{}, value)} do
      {_op, nil} -> expr(false)
      {"over", number} -> expr(^counted() > ^number)
      {"under", number} -> expr(^counted() < ^number)
      _unknown -> expr(false)
    end
  end

  def holds(%{"field" => "on_the_road", "value" => value}, _site_id) do
    case Condition.number(%{}, value) do
      nil -> expr(false)
      days -> expr(^on_the_road() > ^days)
    end
  end

  def holds(%{"field" => "country", "op" => op, "value" => code}, _site_id)
      when is_binary(code),
      do: turned(op, expr(^to_country() == ^code))

  def holds(%{"field" => "custom." <> _name} = condition, site_id),
    do: FieldConditions.holds(condition, [:order], site_id)

  def holds(%{"field" => key} = condition, site_id) when key not in @built_in,
    do: Conditions.of_plugin(RulePart, Order, condition, site_id)

  def holds(_unknown, _site_id), do: expr(false)

  defp total("over", minor, code), do: expr(currency == ^code and total_minor > ^minor)
  defp total("under", minor, code), do: expr(currency == ^code and total_minor < ^minor)

  defp turned("not", holds), do: expr(not (^holds))
  defp turned(_is, holds), do: holds

  defp counted do
    expr(
      fragment(
        "(SELECT count(*) FROM mishka_commerce_orders AS o WHERE o.site_id = ? AND o.customer_id = ? AND NOT o.test AND o.state <> 'ended')",
        site_id,
        customer_id
      )
    )
  end

  defp to_country do
    expr(
      fragment(
        "(SELECT coalesce(o.ship_to->>'country', '') FROM mishka_commerce_orders AS o WHERE o.id = ?)",
        id
      )
    )
  end

  defp on_the_road do
    expr(
      fragment(
        "(SELECT extract(epoch FROM coalesce(max(e.at) FILTER (WHERE e.step_key = 'delivered'), now()) - min(e.at) FILTER (WHERE e.step_key = 'shipped')) / 86400 FROM mishka_commerce_order_events AS e WHERE e.order_id = ? AND e.kind = 'step')",
        id
      )
    )
  end
end
