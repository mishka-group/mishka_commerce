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

  Of a courier with `c:MishkaCommerce.Plugin.Carrier.label/1` it wants a label for a parcel of the store, and proves that:

    * the label is one of the contract, paid in the currency of the store, and the same one when it is asked for again;
    * its page is an `https` address, its paper a PDF or a picture, and every scan it answers can be read;
    * the parcel keeps the label, and its number is that of the courier.
  """

  use ExUnit.CaseTemplate

  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Delivery
  alias MishkaCommerce.Delivery.{Answer, Couriers, Rates, ShippingZone}
  alias MishkaCommerce.Plugin.Carrier
  alias MishkaCommerce.Plugin.Carrier.{Label, Offer, Scan}
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.{Factory, PluginCase, RateCase, SampleParcel}

  using opts do
    quote do: use(MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts]))
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"it says whether it can answer, and why not", &PluginCase.stated!/1},
      {"its prices are amounts in the store's currency, and what a cart is offered", &offered/1},
      {"its label is bought once, and it can be followed and printed", &labelled/1}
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

  defp labelled(%{plugin: plugin, store: store, ready: {module, function}}) do
    if says?(plugin, :label) do
      apply(module, function, [store])
      Test.plug_in(store, plugin)
      parcel = SampleParcel.of(store)
      %{key: key} = plugin.info()
      request = Couriers.request(parcel)
      assert {:ok, [%{} = offer | _more]} = plugin.rates(request)
      {:ok, %Offer{service: service, ref: ref}} = Offer.builder(offer)

      {:ok, wanted} =
        Label.Wanted.builder(%{
          reference: parcel.id,
          service: service,
          ref: ref,
          name: "Mara Voss",
          request: request
        })

      assert {:ok, first} = plugin.label(wanted)
      assert {:ok, again} = plugin.label(wanted)
      assert {:ok, %Label{ref: ref, number: number, cost: cost}} = Label.builder(first)
      assert {:ok, %Label{ref: ^ref, number: ^number}} = Label.builder(again)
      assert to_string(cost.currency) == store.profile.currency

      assert {:ok, %{carrier: ^key, label_ref: ^ref} = parcel} =
               Ash.update(parcel, %{from: key, service: service},
                 action: :buy_label,
                 authorize?: false
               )

      assert parcel.tracking_number == String.replace(number, ~r/\s+/, "")
      followed(plugin, parcel)
    end
  end

  defp labelled(_not_ready), do: :ok

  defp followed(plugin, parcel) do
    if says?(plugin, :page), do: assert("https://" <> _page = plugin.page(parcel.tracking_number))

    if says?(plugin, :paper) do
      assert {:ok, %{type: type, body: <<_first, _rest::binary>>}} =
               plugin.paper(Carrier.Parcel.of(parcel))

      assert type in ["application/pdf", "image/png"]
    end

    if says?(plugin, :scans) do
      assert {:ok, scans} = plugin.scans(Carrier.Parcel.of(parcel))
      for scan <- scans, do: assert({:ok, %Scan{}} = Scan.read(scan))
    end
  end

  defp says?(plugin, function),
    do: Code.ensure_loaded?(plugin) and function_exported?(plugin, function, 1)
end
