# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.TidyPostcodesTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Delivery.Changes.TidyPostcodes

  test "what was typed is parted, in capitals, each once" do
    assert TidyPostcodes.tidy(["d02, D04\nbt1  1aa", " d02 "]) == ["D02", "D04", "BT1 1AA"]
  end

  test "a code of no letter and no digit is left out, since every postcode begins with it" do
    assert TidyPostcodes.tidy(["-, D02,,  "]) == ["D02"]
  end
end
