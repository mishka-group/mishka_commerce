# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.GiftLetterTest do
  use MishkaCommerce.Test.OrderDocumentCase, plugin: MyShop.GiftLetter, async: true
end
