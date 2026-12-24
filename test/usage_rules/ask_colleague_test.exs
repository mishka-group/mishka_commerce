# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.AskColleagueTest do
  use MishkaCommerce.Test.RulePartCase, plugin: MyShop.AskColleague, value: "Anna", async: true
end
