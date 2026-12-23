# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.WalletTest do
  use MishkaCommerce.Test.PayWayCase,
    plugin: MyShop.Wallet,
    sale: %{total: MishkaCommerce.Amount.of("USD", "500.01"), delivery: nil},
    async: true

  alias MishkaCommerce.Amount

  test "a bigger order pays another way", %{store: store} do
    fits = &MyShop.Wallet.fits?(%{total: Amount.of("USD", &1)}, store.site.id)

    assert fits.("500.00")
    refute fits.("500.01")
  end
end
