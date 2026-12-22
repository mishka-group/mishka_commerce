# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.BidiTest do
  use ExUnit.Case, async: true

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.Bidi

  test "each part that says something is kept apart from its neighbours" do
    assert Bidi.isolated(["دبي", nil, "", "250 g"]) == ["\u2068دبي\u2069", "\u2068250 g\u2069"]
  end

  test "a part that is a list is said together" do
    assert [town] = Bidi.isolated([["12345", nil, "دبي"]])
    assert Localized.unmark(town) == "12345 دبي"
  end

  test "nothing to say is nil, not an empty text" do
    assert Bidi.listed([nil, "", [nil]]) == nil
    assert Bidi.dotted([]) == nil
  end
end
