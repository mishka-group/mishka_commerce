# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.CarrierCase do
  @moduledoc """
  What every courier keeps (`MishkaCommerce.Plugin.Carrier`), beside what every plugin does
  (`MishkaCommerce.Test.PluginCase`):

      defmodule MyShop.FastPostTest do
        use MishkaCommerce.Test.CarrierCase,
          plugin: MyShop.FastPost,
          ready: {MyShop.FastPostTest.Stub, :ready},
          async: true
      end

  `ready:` is a module and a function that is given the store and does what the courier needs there, such as an answer
  in place of its account. No real one is ever called. With it the case asks for a parcel and proves that:

    * each offer is one of the contract (`MishkaCommerce.Plugin.Carrier.Offer`), in the currency of the store;
    * no service comes twice;
    * a cart is offered what the courier said, at the price it said.
  """

  use ExUnit.CaseTemplate

  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Delivery
  alias MishkaCommerce.Delivery.{Answer, Rates, ShippingZone}
  alias MishkaCommerce.Plugin.Carrier.Offer
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.{Factory, PluginCase, RateCase}

  using opts do
    quote do: use(MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts]))
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"it says whether it can answer, and why not", &PluginCase.stated!/1},
      {"its prices are amounts in the store's currency, and what a cart is offered", &offered/1}
    ]
  end

  defp offered(%{plugin: plugin, store: store, ready: {module, function}}) do
    apply(module, function, [store])
    assert plugin.state(store.site.id) == :on

    currency = store.profile.currency
    request = RateCase.request(store, currency, 1_100)
    assert {:ok, [_one | _more] = offers} = plugin.rates(request)

    for offer <- offers do
      assert {:ok, %Offer{price: %Money{currency: own}}} = Offer.builder(offer)
      assert to_string(own) == currency
    end

    read = Enum.map(offers, &elem(Offer.builder(&1), 1))
    services = Enum.map(read, & &1.service)
    assert Enum.uniq(services) == services

    Factory.create!(store, ShippingZone, %{name: "Here", countries: ["US"]})
    Test.plug_in(store, plugin)
    Test.put!(store, Delivery.key(:live_prices), true)

    assert {:ok, %Answer{offers: shown}} = Rates.offers(request)

    assert Enum.sort(for %{kind: :carrier} = offer <- shown, do: Amount.plain(offer.price)) ==
             Enum.sort(Enum.map(read, &Amount.plain(&1.price)))
  end

  defp offered(_not_ready), do: :ok
end
