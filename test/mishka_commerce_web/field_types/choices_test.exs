# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.ChoicesTest do
  use ExUnit.Case, async: true

  alias MishkaCommerceWeb.FieldTypes.{ChoiceCards, Countries}

  @cards [
    %{value: "plain", label: "Plain"},
    %{value: :shop, label: "Shop"},
    %{value: "gone", label: "Gone", disabled: true}
  ]

  test "only a card that can be picked is taken" do
    pick = &ChoiceCards.parse_params(&1, %{options: @cards})

    assert pick.("plain") == "plain"
    assert pick.("shop") == :shop
    for hostile <- ["gone", "other", "", nil, %{}, ["plain"]], do: assert(pick.(hostile) == nil)
    assert ChoiceCards.shown(:shop, %{options: @cards}, %{}) == "Shop"
  end

  test "a country is taken once, by its code, and nothing else is" do
    pick = &Countries.parse_params(&1, %{options: &2})

    assert pick.(["", "DE", "FR", "DE"], []) == ["DE", "FR"]
    assert pick.(["XX", "de", "*", %{}, 5, "<b>"], []) == []
    assert pick.(["*", "DE"], rest: true) == ["*", "DE"]
    assert pick.(["FR", "DE"], only: ["DE"]) == ["DE"]
    for hostile <- [nil, "DE", %{"0" => "DE"}], do: assert(pick.(hostile, []) == [])
  end

  test "the list holds the world's countries, and no part of the sea" do
    codes = Countries.codes()

    for code <- ~w(DE IR US JP BR ZA AU TR AE KR), do: assert(code in codes)
    for code <- ~w(AQ BV EU 150 001), do: refute(code in codes)
    assert length(codes) in 230..250
    assert Countries.name("DE") == "Germany"
  end

  test "many countries read as the first five and how many more" do
    assert Countries.shown([], %{}, %{}) == nil

    assert Countries.shown(["FR", "DE"], %{}, %{}) =~ ~r/France.+Germany/u

    assert Countries.shown(Enum.take(Countries.codes(), 9), %{}, %{}) =~ "4"
  end
end
