# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.TooLoudTest do
  use MishkaCommerce.Test.ReturnKindCase, plugin: MyShop.TooLoud, async: true
end
