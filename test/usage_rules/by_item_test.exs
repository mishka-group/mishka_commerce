# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.ByItemTest do
  use MishkaCommerce.Test.RateCase,
    plugin: MyShop.ByItem,
    data: %{"each_minor" => 200, "most" => 20},
    async: true
end
