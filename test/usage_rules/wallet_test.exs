# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.WalletTest do
  use MishkaCommerce.Test.PayWayCase,
    plugin: MyShop.Wallet,
    sale: %{total: %{minor: 50_001, currency: "USD"}, delivery: nil},
    async: true

  test "a bigger order pays another way", %{store: store} do
    fits = &MyShop.Wallet.fits?(%{total: %{minor: &1, currency: "USD"}}, store.site.id)

    assert fits.(50_000)
    refute fits.(50_001)
  end
end
