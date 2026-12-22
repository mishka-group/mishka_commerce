# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Helpers.ChangeWords do
  @moduledoc """
  A row of the store's history (`MishkaCommerce.EventLog`) in words, for `MishkaCommerce.Store.Helpers.Changes`: one
  sentence that says what happened (`text/2`), and the area of the shop it was in (`area/1`).

  A resource that joins the history gets its clauses here. Until then its rows read as in the CMS's Activity, "Batch
  updated", in the area "Commerce".
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Activity.Sources.EventLog, as: Activity
  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCore.Settings
  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.Delivery.{Box, LocalDelivery, PickupPoint, ShippingRate, ShippingZone}
  alias MishkaCommerce.Money
  alias MishkaCommerce.Stock.Location
  alias MishkaCommerce.Store.{SettingChange, ShownCurrency, StoreProfile}

  @hidden "commerce.languages.hidden"
  @delivery [Box, LocalDelivery, PickupPoint, ShippingRate, ShippingZone]

  @doc "The area of the shop the row is about."
  @spec area(struct()) :: String.t()
  def area(%{resource: StoreProfile}), do: gettext("Settings")
  def area(%{resource: ShownCurrency}), do: gettext("Languages and currencies")
  def area(%{resource: Product}), do: gettext("Products")
  def area(%{resource: Location}), do: gettext("Stock")
  def area(%{resource: resource}) when resource in @delivery, do: gettext("Shipping")

  def area(%{resource: SettingChange, data: %{"key" => key}}) do
    case String.split(key, ".") do
      ["commerce", "languages" | _key] -> gettext("Languages and currencies")
      ["commerce", "stock" | _key] -> gettext("Stock")
      ["commerce", "orders" | _key] -> gettext("Orders")
      ["commerce", "buyers" | _key] -> gettext("Customers")
      ["commerce", "delivery" | _key] -> gettext("Shipping")
      _rule -> gettext("Settings")
    end
  end

  def area(_event), do: gettext("Commerce")

  @doc "What happened, given the `name` of the record it happened to, or `nil` when nobody knows it any more."
  @spec text(struct(), String.t() | nil) :: String.t()
  def text(%{resource: StoreProfile, action: action, data: data}, _name),
    do: profile(action, data)

  def text(%{resource: ShownCurrency, action: action, data: data} = event, name) do
    code = data["code"] || name || gettext("a currency")
    currency(action, data, code) || activity(event)
  end

  def text(%{resource: SettingChange, data: data}, _name), do: setting(data)

  def text(%{resource: Product, action: action} = event, name),
    do: product(action, name || gettext("A product")) || activity(event)

  def text(%{resource: Location, action: action} = event, name),
    do: place(action, name || gettext("A place")) || activity(event)

  def text(%{resource: ShippingZone, action: action} = event, name),
    do: zone(action, name || gettext("A zone")) || activity(event)

  def text(%{resource: LocalDelivery, action: action}, _name), do: local_delivery(action)

  def text(%{resource: resource, action: action} = event, name) when resource in @delivery,
    do: delivery(action, name || event.data["name"] || gettext("A rate")) || activity(event)

  def text(event, _name), do: activity(event)

  defp activity(event), do: Activity.entry_from_record(event).message

  defp zone(action, name) when action in [:take_in, :let_out],
    do: gettext("The countries of {$name} were changed", name: name)

  defp zone(:pause, name), do: gettext("{$name} was paused", name: name)
  defp zone(:resume, name), do: gettext("{$name} delivers again", name: name)
  defp zone(action, name), do: delivery(action, name)

  defp delivery(action, name) when action in [:create, :master_create],
    do: gettext("{$name} was made", name: name)

  defp delivery(:update, name), do: gettext("{$name} was changed", name: name)
  defp delivery(:remove, name), do: gettext("{$name} was deleted", name: name)
  defp delivery(:restore, name), do: gettext("{$name} was brought back", name: name)
  defp delivery(:offer, name), do: gettext("{$name} is offered at the checkout", name: name)
  defp delivery(:make_usual, name), do: gettext("{$name} is the usual box", name: name)

  defp delivery(:withhold, name),
    do: gettext("{$name} is no longer offered at the checkout", name: name)

  defp delivery(action, name) when action in [:put_first, :put_back],
    do: gettext("{$name} was moved in its zone", name: name)

  defp delivery(_other, _name), do: nil

  defp local_delivery(:offer), do: gettext("The local delivery is offered")
  defp local_delivery(:withhold), do: gettext("The local delivery is no longer offered")
  defp local_delivery(_saved), do: gettext("The local delivery was changed")

  defp profile(:install, _data), do: gettext("The store was made")
  defp profile(:system_set_up, _data), do: gettext("The store was set up and opened")
  defp profile(:pause, _data), do: gettext("The store was paused")
  defp profile(:open, _data), do: gettext("The store was opened")

  defp profile(:renumber, %{"order_prefix" => prefix}),
    do: gettext("Order prefix set to {$prefix}", prefix: prefix)

  defp profile(:change_currency, %{"currency" => code}),
    do: gettext("The store charges in {$currency}", currency: Money.currency_name(code))

  defp profile(_details, _data), do: gettext("The details of the store were changed")

  defp currency(:create, _data, code),
    do: gettext("{$code} added as a shown currency", code: code)

  defp currency(:update, %{"rate" => rate}, code) do
    gettext("The rate of {$code} was set to {$rate}", code: code, rate: decimal(rate))
  end

  defp currency(:switch, %{"on" => true}, code),
    do: gettext("Prices are shown in {$code} again", code: code)

  defp currency(:switch, _data, code),
    do: gettext("Prices are no longer shown in {$code}", code: code)

  defp currency(:destroy, _data, code),
    do: gettext("{$code} was removed from the shown currencies", code: code)

  defp currency(_action, _data, _code), do: nil

  defp decimal(rate) do
    case Decimal.cast(rate) do
      {:ok, rate} ->
        plain = Decimal.normalize(rate)
        Localized.number(plain, fractional_digits: plain |> Decimal.scale() |> max(0))

      :error ->
        to_string(rate)
    end
  end

  defp setting(%{"key" => @hidden, "item" => language, "change" => "added"}),
    do: gettext("{$language} is no longer shown in the shop", language: Languages.name(language))

  defp setting(%{"key" => @hidden, "item" => language, "change" => "removed"}),
    do: gettext("{$language} is shown in the shop again", language: Languages.name(language))

  defp setting(%{"key" => @hidden}), do: gettext("The languages of the shop were changed")

  defp setting(%{"key" => key} = data) do
    case MishkaCommerce.Settings.definition(key) do
      %{label: label} = definition when is_binary(label) ->
        set(definition, Settings.text(label), data)

      _gone ->
        gettext("A setting that is gone now was changed")
    end
  end

  defp set(_definition, label, %{"item" => item, "change" => "added"}) when is_binary(item),
    do: gettext("{$setting}: {$item} added", setting: label, item: item)

  defp set(_definition, label, %{"item" => item, "change" => "removed"}) when is_binary(item),
    do: gettext("{$setting}: {$item} removed", setting: label, item: item)

  defp set(%{type: :boolean}, label, %{"value" => "true"}),
    do: gettext("Turned on: {$setting}", setting: label)

  defp set(%{type: :boolean}, label, %{"value" => "false"}),
    do: gettext("Turned off: {$setting}", setting: label)

  defp set(%{type: :integer} = definition, label, %{"value" => value}) when is_binary(value) do
    case {Integer.parse(value), definition[:unit]} do
      {{number, ""}, unit} when is_binary(unit) ->
        gettext("{$setting}: {$number} {$unit}",
          setting: label,
          number: Localized.number(number),
          unit: Settings.text(unit)
        )

      _no_unit ->
        gettext("{$setting}: {$value}", setting: label, value: value)
    end
  end

  defp set(_definition, label, %{"value" => value}) when is_binary(value),
    do: gettext("{$setting}: {$value}", setting: label, value: value)

  defp set(_definition, label, _data),
    do: gettext("A new value was saved for: {$setting}", setting: label)

  defp product(action, name) when action in [:create, :master_create],
    do: gettext("{$product} was made, as a draft", product: name)

  defp product(:duplicate, name),
    do: gettext("{$product} was made, as a copy of another product", product: name)

  defp product(action, name) when action in [:update, :master_update],
    do: gettext("{$product} was changed", product: name)

  defp product(:set_language, name),
    do: gettext("{$product} was shown or hidden in one of its languages", product: name)

  defp product(:publish, name), do: gettext("{$product} went live", product: name)
  defp product(:unpublish, name), do: gettext("{$product} is a draft again", product: name)
  defp product(:hide, name), do: gettext("{$product} was hidden from the shop", product: name)
  defp product(:archive, name), do: gettext("{$product} was archived", product: name)

  defp product(:restore, name),
    do: gettext("{$product} is back from the archive, as a draft", product: name)

  defp product(:destroy, name), do: gettext("{$product} was deleted for good", product: name)
  defp product(_action, _name), do: nil

  defp place(action, name) when action in [:create, :master_create],
    do: gettext("{$place} was added as a place of the stock", place: name)

  defp place(action, name) when action in [:update, :master_update],
    do: gettext("{$place} was changed", place: name)

  defp place(action, name) when action in [:remove, :master_remove],
    do: gettext("{$place} is no longer a place of the stock", place: name)

  defp place(action, name) when action in [:bring_back, :master_bring_back],
    do: gettext("{$place} is a place of the stock again", place: name)

  defp place(_action, _name), do: nil
end
