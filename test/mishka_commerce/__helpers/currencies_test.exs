# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.CurrenciesTest do
  use ExUnit.Case, async: true

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.Currencies

  test "only money a shop can charge in is offered" do
    codes = for {_name, code} <- Currencies.options(), do: code

    assert Enum.all?(~w(USD EUR JPY IRR KWD XAF XCD XCG XOF XPF), &(&1 in codes))
    assert Enum.filter(codes, &(&1 in ~w(XXX XTS XAU XAG XPD XPT XDR XUA XSU))) == []
    refute Currencies.known?("XAU")
  end

  test "they stand in the alphabetical order of the reader's language" do
    names = for {name, _code} <- Currencies.options(), do: name
    assert names == Localized.sort(names)
  end

  test "a code is kept in capitals, one out of use too, and what is no currency is refused" do
    assert Currencies.code(:currency, "usd") == {:ok, :currency, "USD"}
    assert Currencies.code(:currency, "DEM") == {:ok, :currency, "DEM"}

    for wrong <- ["XYZ1", "", nil, 5],
        do: assert({:error, :currency, "" <> _} = Currencies.code(:currency, wrong))
  end

  test "a currency has a name in words, and one nobody knows is its code" do
    assert Currencies.name("USD") == "US dollar"
    assert Currencies.name("XYZ1") == "XYZ1"
  end
end
