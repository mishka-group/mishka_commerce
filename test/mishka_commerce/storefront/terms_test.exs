# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.TermsTest do
  @moduledoc "What a visitor typed, as the words the database looks for: none of it is ever read as a rule."

  use ExUnit.Case, async: true

  alias MishkaCommerce.Storefront.Terms

  @everywhere ["name", "text"]

  test "is small letters and single spaces, and nothing for what is no text" do
    assert Terms.typed("  Blue \n\t  MUG ") == "blue mug"
    assert Terms.typed(<<255, 0>>) == ""
    assert Terms.typed(%{"q" => "mug"}) == ""
    assert "x" |> String.duplicate(500) |> Terms.typed() |> String.length() == 100
  end

  test "names a place only when the store looks in one of them" do
    assert Terms.query("mug", places: @everywhere) == "('mug':*)"
    assert Terms.query("mug", places: ["text"]) == "('mug':*B)"
    assert Terms.query("mug", places: ["sku"]) == "('mug':*D)"

    assert "mug blue" |> Terms.query(places: @everywhere) |> Terms.in_names() ==
             "('mug':*A) & ('blue':*A)"

    assert Terms.in_names("('mug':*A)") == "('mug':*A)"
  end

  test "finds the words that mean the same, the longest first" do
    same = [["mug", "cup"], ["tea pot", "teapot"]]

    assert Terms.query("tea pot mug", places: @everywhere, same: same) ==
             "(('tea':* & 'pot':*) | 'teapot':*) & ('mug':* | 'cup':*)"
  end

  test "a sign of the search language is a letter like another" do
    assert Terms.query("a' | !b\\", places: @everywhere) == "('a ':*) & ('|':*) & ('!b ':*)"
  end

  test "says which line of the same words is wrong" do
    assert Terms.same("mug = Cup\n\nplate = dish") == {:ok, [["mug", "cup"], ["plate", "dish"]]}
    assert Terms.same("mug = cup\nplate") == {:error, {:one_word, 2}}
    assert Terms.same("mug = " <> String.duplicate("x", 31)) == {:error, {:too_long, 1}}
    assert Terms.same(String.duplicate("a = b\n", 41)) == {:error, :too_many_lines}
  end
end
