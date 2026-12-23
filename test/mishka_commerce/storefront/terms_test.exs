# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.TermsTest do
  @moduledoc "What a visitor typed, as the words the database looks for: none of it is ever read as a rule."

  use ExUnit.Case, async: true

  alias MishkaCommerce.Storefront.Terms

  test "is small letters and single spaces, and nothing for what is no text" do
    assert Terms.typed("  Blue \n\t  MUG ") == "blue mug"
    assert Terms.typed(<<255, 0>>) == ""
    assert Terms.typed(%{"q" => "mug"}) == ""
    assert "x" |> String.duplicate(500) |> Terms.typed() |> String.length() == 100
  end

  test "keeps the sign that joins a Persian word to its ending" do
    assert Terms.typed("فنجان\u200Cها") == "فنجان\u200Cها"
    assert Terms.typed("mug\u200B\u202Ecup") == "mug cup"
  end

  test "is every word it has to have, each as the ways to say it, the longest first" do
    same = [["mug", "cup"], ["tea pot", "teapot"]]

    assert Terms.query("blue mug", []) == [[["blue"]], [["mug"]]]

    assert Terms.query("tea pot mug", same) ==
             [[["tea", "pot"], ["teapot"]], [["mug"], ["cup"]]]
  end

  test "finds a line of words that mean the same without the accents and the ال of a word" do
    assert Terms.query("cafe", [["café", "coffee"]]) == [[["café"], ["coffee"]]]
    assert Terms.query("القهوه", [["قهوة", "coffee"]]) == [[["قهوة"], ["coffee"]]]
  end

  test "says which line of the same words is wrong" do
    assert Terms.same("mug = Cup\n\nplate = dish") == {:ok, [["mug", "cup"], ["plate", "dish"]]}
    assert Terms.same("mug = cup\nplate") == {:error, {:one_word, 2}}
    assert Terms.same("mug = " <> String.duplicate("x", 31)) == {:error, {:too_long, 1}}
    assert Terms.same(String.duplicate("a = b\n", 41)) == {:error, :too_many_lines}
  end
end
