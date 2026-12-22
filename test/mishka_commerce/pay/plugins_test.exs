# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

for way <- [Card, PayPal, CashOnDelivery, BankTransfer, PayAtPickup] do
  defmodule Module.concat(MishkaCommerce.Pay.Ways, "#{inspect(way)}Test") do
    use MishkaCommerce.Test.PayWayCase,
      plugin: Module.concat(MishkaCommerce.Pay.Ways, way),
      async: true
  end
end

defmodule MishkaCommerce.Pay.TaxServices.OfProviderTest do
  use MishkaCommerce.Test.TaxServiceCase,
    plugin: MishkaCommerce.Pay.TaxServices.OfProvider,
    ready: {__MODULE__, :connect},
    async: true

  alias MishkaCommerce.Test.Pay

  def connect(store) do
    keys = Pay.made_up("stripe", :test)

    MishkaCommerce.connect_provider!(%{provider: "stripe", test_keys: keys},
      tenant: store.site.id,
      authorize?: false
    )

    Pay.bank(store)
  end
end
