# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.ColourTest do
  use MishkaCommerce.Test.FieldKindCase,
    plugin: MyShop.Colour,
    value: "#5b57d6",
    wrong: "mauve",
    async: true
end
