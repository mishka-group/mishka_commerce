# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.AsItIsTest do
  @moduledoc "An email says what is true of its order at the moment it leaves."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Mail, Sales}
  import MishkaCommerce.Test.Storefront, only: [shop_pages: 1]

  alias MishkaCommerce.Mail.{Kind, Words}
  alias MishkaCommerce.Orders.Counting
  alias MishkaCommerce.Pay.Payment

  defp kiln, do: world() |> store(:kiln) |> person(:owner) |> shop_pages()

  defp says(world, email) do
    world = mails_go(world)
    %{subject: subject} = world |> letters(email) |> List.last()

    assert_received {:email, %{subject: ^subject, text_body: text}}
    text
  end

  defp gives_back(world, name, provider) do
    %{id: id} = thing(world, name)

    Payment
    |> Ash.read!(tenant: site_id(world), authorize?: false)
    |> Enum.find(&(&1.order_id == id))
    |> Ash.Seed.update!(%{amount_refunded: Decimal.new("10.00"), provider: provider})

    {:ok, _order} = Counting.count(id, site_id(world))
    world
  end

  test "an order nobody touched is being packed" do
    assert kiln() |> sold(:mug) |> says("confirm") =~ "We are packing it now."
  end

  test "an order that was handed over before its email left is on its way" do
    text =
      kiln() |> sold(:mug) |> moves(:mug, "packed") |> moves(:mug, "shipped") |> says("confirm")

    refute text =~ "packing it now"
    refute text =~ "when it leaves"
    assert text =~ "on its way"
  end

  test "one the buyer has already is a receipt" do
    text =
      kiln()
      |> sold(:mug)
      |> moves(:mug, "packed")
      |> moves(:mug, "shipped")
      |> moves(:mug, "delivered")
      |> says("confirm")

    refute text =~ "packing it now"
    assert text =~ "You have it already."
  end

  test "one the buyer made in the shop and took along is a receipt" do
    line = %{
      reference: "1",
      name: "Mug",
      quantity: 1,
      unit: "50.00",
      total: "50.00",
      delivered: false
    }

    taken = [lines: [line], items: "50.00", total: "50.00", delivery: nil, ship_to: nil]
    text = kiln() |> sold(:mug, taken) |> says("confirm")
    refute text =~ "packing it now"
    assert text =~ "You have it already."
  end

  test "one the buyer picks up never leaves" do
    pickup = %{
      key: "pickup:" <> Ash.UUIDv7.generate(),
      name: "Pick up",
      pickup_point_id: Ash.UUIDv7.generate()
    }

    text = kiln() |> sold(:mug, delivery: pickup) |> says("confirm")
    assert text =~ "when you can pick it up"
  end

  test "money that went back by hand is said as by hand" do
    text = kiln() |> sold(:mug) |> gives_back(:mug, "offline") |> says("refund")
    refute text =~ "the way you paid"
    refute text =~ "working days"
    assert text =~ "by hand"
  end

  test "money that went back through the provider goes the way it came" do
    assert kiln() |> sold(:mug) |> gives_back(:mug, "stripe") |> says("refund") =~
             "back the way you paid"
  end

  test "every text of a kind is one the page Translations knows" do
    known = Words.all()
    for %{instead: instead} <- Kind.own(), text <- Map.values(instead), do: assert(text in known)
  end
end
