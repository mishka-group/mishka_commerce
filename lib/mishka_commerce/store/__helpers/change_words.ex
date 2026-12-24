# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Helpers.ChangeWords do
  @moduledoc """
  A row of the store's history (`MishkaCommerce.EventLog`) in words, for `MishkaCommerce.Store.Helpers.Changes`: one
  sentence that says what happened (`text/2`), and the area of the shop it was in (`area/1`).

  A resource of Commerce that joins the history gets its clauses here, in `MishkaCommerce.Store.Helpers.SalesWords` or in
  `MishkaCommerce.Store.Helpers.CustomWords`; a plugin's says its own (`MishkaCommerce.Store.Told`). A test asks `missing/1` of each.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias AshEvents.Events.Info, as: Events
  alias MishkaCmsCore.Activity.Sources.EventLog, as: Activity
  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCore.Settings
  alias MishkaCommerce.Catalogue.{Collection, Product, Variant}
  alias MishkaCommerce.Delivery.{Box, LocalDelivery, PickupPoint, ShippingRate, ShippingZone}
  alias MishkaCommerce.Helpers.Currencies
  alias MishkaCommerce.Offers.Discount
  alias MishkaCommerce.Orders.FlowStep
  alias MishkaCommerce.Pay.{Connection, TaxRegistration, Way}
  alias MishkaCommerce.Settings, as: StoreSettings
  alias MishkaCommerce.Stock.Location
  alias MishkaCommerce.Store.Helpers.{CustomWords, SalesWords}
  alias MishkaCommerce.Store.{SettingChange, ShownCurrency, StoreProfile}

  @hidden "commerce.languages.hidden"
  @custom CustomWords.resources()
  @delivery [Box, LocalDelivery, PickupPoint, ShippingRate, ShippingZone]

  @doc "The area of the shop the row is about."
  @spec area(struct()) :: String.t()
  def area(%{resource: StoreProfile}), do: gettext("Settings")
  def area(%{resource: ShownCurrency}), do: gettext("Languages and currencies")
  def area(%{resource: resource}) when resource in [Product, Variant], do: gettext("Products")
  def area(%{resource: Collection}), do: gettext("Collections")
  def area(%{resource: Discount}), do: gettext("Discounts")
  def area(%{resource: resource}) when resource in [Connection, Way], do: gettext("Payments")
  def area(%{resource: TaxRegistration}), do: gettext("Tax")
  def area(%{resource: FlowStep}), do: gettext("Order flow")
  def area(%{resource: Location}), do: gettext("Stock")
  def area(%{resource: resource}) when resource in @delivery, do: gettext("Shipping")
  def area(%{resource: resource}) when resource in @custom, do: CustomWords.area(resource)

  def area(%{resource: SettingChange, data: %{"key" => key}}) do
    case String.split(key, ".") do
      ["commerce", "languages" | _key] -> gettext("Languages and currencies")
      ["commerce", "stock" | _key] -> gettext("Stock")
      ["commerce", "orders" | _key] -> gettext("Orders")
      ["commerce", "buyers" | _key] -> gettext("Customers")
      ["commerce", "delivery" | _key] -> gettext("Shipping")
      ["commerce", area | _key] when area in ["emails", "notices"] -> gettext("Emails")
      _rule -> gettext("Settings")
    end
  end

  def area(%{resource: resource}),
    do: if(told?(resource), do: resource.told_in(), else: gettext("Commerce"))

  @doc """
  What happened, given the `name` of the record it happened to, or `nil` when nobody knows it any more. An action nobody
  gave a sentence (`missing/1`) reads as in the CMS's Activity.
  """
  @spec text(struct(), String.t() | nil) :: String.t()
  def text(event, name), do: said(event, name) || Activity.entry_from_record(event).message

  @doc "The actions `resource` writes in the history that have no sentence. None is right."
  @spec missing(module()) :: [atom()]
  def missing(resource) do
    for action <- written(resource),
        event = %{resource: resource, action: action, data: %{"key" => "commerce.none"}},
        said(event, nil) in [nil, ""],
        do: action
  end

  defp written(resource) do
    case Events.events_only_actions(resource) do
      {:ok, only} -> only
      :error -> writes(resource) -- Events.events_ignore_actions!(resource)
    end
  end

  defp writes(resource) do
    for %{name: name, type: type} <- Ash.Resource.Info.actions(resource),
        type in [:create, :update, :destroy],
        do: name
  end

  defp said(%{resource: StoreProfile, action: action, data: data}, _name),
    do: profile(action, data)

  defp said(%{resource: ShownCurrency, action: action, data: data}, name),
    do: currency(action, data, data["code"] || name || gettext("a currency"))

  defp said(%{resource: SettingChange, data: data}, _name), do: setting(data)

  defp said(%{resource: Product, action: action}, name),
    do: product(action, name || gettext("A product"))

  defp said(%{resource: Variant}, _name), do: gettext("The variants of a product were changed")

  defp said(%{resource: Collection, action: action}, name),
    do: collection(action, name || gettext("A collection"))

  defp said(%{resource: Location, action: action}, name),
    do: place(action, name || gettext("A place"))

  defp said(%{resource: ShippingZone, action: action}, name),
    do: zone(action, name || gettext("A zone"))

  defp said(%{resource: LocalDelivery, action: action}, _name), do: local_delivery(action)

  defp said(%{resource: resource, action: action, data: data}, name) when resource in @delivery,
    do: delivery(action, name || data["name"] || gettext("A rate"))

  defp said(%{resource: resource, action: action, data: data}, name) when resource in @custom,
    do: CustomWords.text(resource, action, data, name || data["name"])

  defp said(%{resource: resource, action: action, data: data}, name) do
    if told?(resource),
      do: resource.told(action, data, name || data["name"]),
      else: SalesWords.text(resource, action, data, name || data["name"])
  end

  defp told?(resource),
    do: Code.ensure_loaded?(resource) and function_exported?(resource, :told, 3)

  defp collection(action, name) when action in [:create, :master_create],
    do: gettext("The collection {$name} was made", name: name)

  defp collection(:show, name),
    do: gettext("Where the collection {$name} shows was changed", name: name)

  defp collection(action, name) when action in [:add_products, :take_out, :place, :arrange],
    do: gettext("The products of the collection {$name} were changed", name: name)

  defp collection(action, name) when action in [:add_rule, :drop_rule],
    do: gettext("The rules of the collection {$name} were changed", name: name)

  defp collection(:move_in_menu, name),
    do: gettext("The collection {$name} was moved in the menu", name: name)

  defp collection(:update, name),
    do: gettext("The collection {$name} was changed", name: name)

  defp collection(:remove, name),
    do: gettext("The collection {$name} was deleted", name: name)

  defp collection(:restore, name),
    do: gettext("The collection {$name} was brought back", name: name)

  defp collection(:save_fields, name),
    do: gettext("The custom fields of the collection {$name} were filled in", name: name)

  defp collection(_other, _name), do: nil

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

  defp profile(:set_goal, _data), do: gettext("The goal of the month was changed")

  defp profile(:change_currency, %{"currency" => code}),
    do: gettext("The store charges in {$currency}", currency: Currencies.name(code))

  defp profile(_details, _data), do: gettext("The details of the store were changed")

  defp currency(:create, _data, code),
    do: gettext("{$code} added as a shown currency", code: code)

  defp currency(:update, %{"rate" => rate}, code) do
    gettext("The rate of {$code} was set to {$rate}", code: code, rate: decimal(rate))
  end

  defp currency(:update, _data, code),
    do: gettext("How prices are shown in {$code} was changed", code: code)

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
    case Integer.parse(value) do
      {number, ""} ->
        gettext("{$setting}: {$value}",
          setting: label,
          value: StoreSettings.amount(definition.key, number)
        )

      _no_number ->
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

  defp product(:save_fields, name),
    do: gettext("The custom fields of {$product} were filled in", product: name)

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
