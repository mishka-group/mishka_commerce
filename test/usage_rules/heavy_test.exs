# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.HeavyTest do
  use MishkaCommerce.Test.RulePartCase, plugin: MyShop.Heavy, op: "over", value: 20, async: true
end
