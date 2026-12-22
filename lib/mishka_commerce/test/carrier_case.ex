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

    * each offer has a service, a name, a whole price and the currency of the store;
    * no service comes twice;
    * a cart is offered what the courier said, at the price it said.
  """

  use ExUnit.CaseTemplate

  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCommerce.Delivery
  alias MishkaCommerce.Delivery.{Answer, Rates, ShippingZone}
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.{Factory, RateCase}

  using opts do
    quote do: use(MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts]))
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"it says whether it can answer, and why not", &stated/1},
      {"its prices are whole, of the store's currency, and what a cart is offered", &offered/1}
    ]
  end

  defp stated(%{plugin: plugin, other: other}) do
    case plugin.state(other.site.id) do
      :on -> :ok
      {:off, sentence} -> assert is_binary(sentence) and String.trim(sentence) != ""
    end
  end

  defp offered(%{plugin: plugin, store: store, ready: {module, function}}) do
    apply(module, function, [store])
    assert plugin.state(store.site.id) == :on

    currency = store.profile.currency
    request = RateCase.request(store, currency, 1_100)
    assert {:ok, [_one | _more] = offers} = plugin.rates(request)

    for offer <- offers do
      assert %{service: service, name: name, currency: ^currency, price_minor: minor} = offer
      assert is_binary(service) and is_binary(name) and is_integer(minor) and minor >= 0
    end

    services = Enum.map(offers, & &1.service)
    assert Enum.uniq(services) == services

    Factory.create!(store, ShippingZone, %{name: "Here", countries: ["US"]})
    Test.plug_in(store, plugin)
    Test.put!(store, Delivery.key(:live_prices), true)

    assert {:ok, %Answer{offers: shown}} = Rates.offers(request)

    assert Enum.sort(for %{kind: :carrier} = offer <- shown, do: offer.price_minor) ==
             Enum.sort(Enum.map(offers, & &1.price_minor))
  end

  defp offered(_not_ready), do: :ok
end
