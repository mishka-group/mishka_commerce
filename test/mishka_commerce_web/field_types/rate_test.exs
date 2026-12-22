# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.RateTest do
  use ExUnit.Case, async: true

  alias MishkaCmsCore.Test.Text
  alias MishkaCommerceWeb.FieldTypes.Rate

  defp example(rate, from, to, neat? \\ true),
    do: rate |> Rate.example(from: from, to: to, neat?: neat?) |> Text.unmarked()

  test "a rounded example says what the price comes to, and what a visitor sees instead" do
    said = example("0.2723", "AED", "USD")
    assert said =~ "6.54"
    assert said =~ "rounded up to $6.99"
  end

  test "an example that is not rounded says nothing of it" do
    for said <- [example("0.2723", "AED", "USD", false), example("0.291250", "AED", "USD")] do
      refute said =~ "rounded"
    end
  end

  test "a price that a hundredth takes down is not said to go up" do
    said = example("0.25", "AED", "USD")
    assert said =~ "6.00"
    assert said =~ "5.99"
    refute said =~ "up"
  end
end
