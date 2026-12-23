# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Kinds.SecondCheaperTest do
  use MishkaCommerce.Test.DiscountKindCase,
    plugin: MishkaCommerce.Test.Kinds.SecondCheaper,
    data: %{"percent" => 50},
    async: true

  import MishkaCommerce.Test.{Assertions, World}

  import MishkaCommerce.Test.Offers

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Offers.Kinds
  alias MishkaCommerce.Test.Kinds.SecondCheaper

  @facts [code: "SECOND", kind: "test.second_cheaper", percent: nil, data: %{"percent" => 50}]

  test "a store with the plugin sells with it, and one without does not" do
    world = world() |> store(:kiln) |> plug_in(SecondCheaper) |> discount(:second, @facts)
    two = [lines: [%{id: "mug", unit: "24.00", quantity: 2}]]

    assert Amount.plain(price(world, "SECOND", cart: two).off) == "12.00"
    assert Kinds.gives(thing(world, :second)) == "The second one 50% off"

    off = switch(world, "test.second_cheaper", false)
    applied = price(off, "SECOND", cart: two)
    assert {Amount.plain(applied.off), applied.why_not.reason} == {"0.00", :unknown}
  end

  test "its own fields are checked as it is saved" do
    world = world() |> store(:kiln) |> person(:owner) |> plug_in(SecondCheaper)

    for data <- [%{}, %{"percent" => 101}, %{"percent" => "a lot"}] do
      facts = %{name: "Second", code: "SECOND", kind: "test.second_cheaper", data: data}

      world
      |> act("makes one", &MishkaCommerce.create_discount(facts, as(&1)))
      |> assert_refused("what this kind asks for")
    end
  end
end
