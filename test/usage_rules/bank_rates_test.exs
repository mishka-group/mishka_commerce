# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.BankRatesTest do
  use MishkaCommerce.Test.MarketCase, plugin: MyShop.BankRates, base: "EUR", async: true
end
