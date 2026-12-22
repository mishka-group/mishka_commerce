# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

if Code.ensure_loaded?(MishkaCommerce.Test.Bank) do
  defmodule MishkaCommerce.Pay.ByHandTest do
    # A provider of another package joins the node's list of providers, so this module is not async.
    use MishkaCommerce.Test.Case, async: false

    import MishkaCommerce.Test.Pay, only: [connected: 3, payments: 1]
    import MishkaCommerce.Test.Shop

    alias MishkaCommerce.Pay
    alias MishkaCommerce.Pay.Moves
    alias MishkaCommerce.Test.{Bank, Orders}

    test "a way that a person settles works for a provider nobody here knows" do
      MishkaCommerce.Test.plug_in(Bank)
      world = shop() |> connected("test_bank", mode: :live)
      orders = orders(world)

      checkout = opened(world, %{way: "test_bank"})
      assert %{by_hand: true, provider: "test_bank", key_set: :live} = checkout
      {:ok, now} = Pay.refresh(checkout)
      assert Pay.place_order(now) == :done
      assert %{state: :waiting} = Moves.now(checkout)

      [payment] = payments(world)
      paid = silently(world, payment.provider_id, status: "paid")
      drive(paid)
      assert %{state: :settled} = Moves.now(checkout)
      assert [{order, :ok}, {order, :waiting}] = Orders.said(orders)

      assert {:ok, _back} = Pay.refund(paid, usd(500), reference: "r", by: "mara", note: "broken")
      assert_received {:refund, "mara", "broken"}
    end
  end
end
