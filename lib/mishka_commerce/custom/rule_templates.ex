# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.RuleTemplates do
  @moduledoc """
  Rules a seller starts from: the form of a new rule filled in, with amounts that fit the store. One that asks for what the store does
  not have, such as cash on delivery, is left out.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.{Amount, Conditions}
  alias MishkaCommerce.Custom.Moments
  alias MishkaCommerce.Orders.Order

  @asked 200

  @type template :: %{
          key: String.t(),
          icon: String.t(),
          name: String.t(),
          why: String.t(),
          event: String.t(),
          conditions: [map()],
          steps: [map()]
        }

  @doc """
  The templates for the store. `parts` has what can be asked and done about an order and a product
  (`MishkaCommerceWeb.Parts.Custom.RuleWords.parts/2`).
  """
  @spec all(String.t(), String.t(), map()) :: [template()]
  def all(site_id, currency, parts) do
    large = large(site_id, currency)
    home = home(site_id)

    [
      %{
        key: "check",
        icon: "pause",
        name: gettext("Check a large order by hand"),
        why: gettext("Nothing leaves before somebody looked at it."),
        event: "order.paid",
        conditions: [asks("total", "over", large)],
        steps: [%{"field" => "hold"}, %{"field" => "tell"}]
      },
      %{
        key: "thank",
        icon: "spark",
        name: gettext("Thank a large order"),
        why: gettext("A card in the parcel makes a buyer come back."),
        event: "order.paid",
        conditions: [asks("total", "over", large)],
        steps: [does("slip", gettext("Put a thank-you card in the parcel"))]
      },
      %{
        key: "small",
        icon: "bolt",
        name: gettext("Send small orders first"),
        why: gettext("They are packed in a minute."),
        event: "order.paid",
        conditions: [asks("total", "under", small(large))],
        steps: [%{"field" => "pack_first"}]
      },
      %{
        key: "abroad",
        icon: "globe",
        name: gettext("Customs form for parcels abroad"),
        why: gettext("A parcel without the form comes back."),
        event: "order.paid",
        conditions: [asks("country", "not", home)],
        steps: [does("slip", gettext("Add the customs form"))]
      },
      %{
        key: "first",
        icon: "user",
        name: gettext("Mark a first order"),
        why: gettext("So the team can write a personal line."),
        event: "order.placed",
        conditions: [%{"field" => "first_order"}],
        steps: [does("tag_buyer", gettext("First order"))]
      },
      %{
        key: "loyal",
        icon: "star",
        name: gettext("Mark a buyer who comes back"),
        why: gettext("A discount can be for them alone."),
        event: "order.delivered",
        conditions: [asks("buyer_orders", "over", 3)],
        steps: [does("tag_buyer", gettext("Regular"))]
      },
      %{
        key: "cash",
        icon: "phone",
        name: gettext("Call before sending a cash order"),
        why: gettext("An order nobody opens the door for costs two trips."),
        event: "order.placed",
        conditions: [asks("way", "is", cash(parts))],
        steps: [%{"field" => "hold"}, does("note", gettext("Call the buyer first"))]
      },
      %{
        key: "slow",
        icon: "truck",
        name: gettext("Tell the team when a parcel is slow"),
        why: gettext("So you write to the buyer before they write to you."),
        event: "shipment.slow",
        conditions: [],
        steps: [%{"field" => "tell"}]
      },
      %{
        key: "low",
        icon: "layers",
        name: gettext("Tell the team when stock runs low"),
        why: gettext("So it is bought again in time."),
        event: "stock.low",
        conditions: [],
        steps: [%{"field" => "tell"}]
      }
    ]
    |> Enum.filter(&fits?(&1, parts))
  end

  defp asks(field, op, value), do: %{"field" => field, "op" => op, "value" => value}
  defp does(step, value), do: %{"field" => step, "value" => value}

  defp fits?(%{event: event, conditions: conditions, steps: steps}, parts) do
    %{asked: asked, done: done} = parts[Moments.subject(event)]
    Conditions.problem(conditions, asked) == nil and Conditions.problem(steps, done) == nil
  end

  defp cash(%{order: %{asked: asked}}) do
    ways = Enum.find(asked, %{choices: []}, &(&1.key == "way")).choices
    Enum.find_value(ways, fn {_label, way} -> way =~ "cash" && way end)
  end

  defp home(site_id) do
    case MishkaCommerce.public_store_profile(tenant: site_id, not_found_error?: false) do
      {:ok, %{home_country: country}} -> country
      _no_store -> nil
    end
  end

  @doc "An amount that is large for the store, as a condition holds it: twice the middle of its last orders, rounded."
  @spec large(String.t(), String.t()) :: map()
  def large(site_id, currency) do
    Order
    |> Ash.Query.filter(currency == ^currency and not test)
    |> Ash.Query.sort(placed_at: :desc)
    |> Ash.Query.limit(@asked)
    |> Ash.Query.select([:total])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(& &1.total.amount)
    |> Enum.sort(Decimal)
    |> middle()
    |> doubled(currency)
    |> Amount.kept()
  end

  defp middle(totals) do
    middle = Enum.at(totals, div(length(totals), 2))
    if middle && Decimal.positive?(middle), do: middle
  end

  defp doubled(nil, currency),
    do: Amount.of(currency, Integer.pow(10, 4 - Amount.places(currency)))

  defp doubled(amount, currency) do
    twice = Decimal.mult(amount, 2)
    digits = twice |> Decimal.round() |> Decimal.to_integer() |> Integer.digits() |> length()
    Amount.of(currency, Decimal.round(twice, min(2 - digits, Amount.places(currency))))
  end

  defp small(large) do
    large |> Amount.held() |> Money.div!(4) |> Amount.round() |> Amount.kept()
  end
end
