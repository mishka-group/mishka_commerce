# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.MomentsTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Buyers, Catalogue, Mail, Sales}
  import MishkaCommerce.Test.Storefront, only: [shop_pages: 1]
  import Swoosh.TestAssertions

  alias MishkaCommerce.Orders.Counting
  alias MishkaCommerce.Pay.Payment
  alias MishkaCommerce.Test.Stock, as: Shelf

  defp kiln, do: world() |> store(:kiln) |> speaks(["en", "es"]) |> person(:owner) |> shop_pages()

  defp gives_back(world, name, amount) do
    %{id: id} = thing(world, name)

    Payment
    |> Ash.read!(tenant: site_id(world), authorize?: false)
    |> Enum.find(&(&1.order_id == id))
    |> Ash.Seed.update!(%{amount_refunded: Decimal.new(amount)})

    {:ok, _order} = Counting.count(id, site_id(world))
    world
  end

  defp changed(world, name, facts) do
    Ash.Seed.update!(now(world, name), Map.new(facts))
    world
  end

  defp sent(world), do: for(%{state: :sent, email: email} <- letters(world), do: email)

  describe "an order that is paid" do
    test "is confirmed once, in the language of its buyer, as HTML and as plain text" do
      world =
        kiln()
        |> translates("es", %{
          "Thank you for your order" => "Gracias por tu pedido",
          "We are packing it now. You get another email when it leaves." => "Gracias, Mara."
        })
        |> sold(:mug, email: "mara@example.com", customer_name: "Mara", language: "es")
        |> mails_go()
        |> mails_go()

      assert [%{state: :sent, language: "es"} = letter] = letters(world, "confirm")
      assert letter.subject =~ thing(world, :mug).number

      assert_email_sent(fn email ->
        assert [{_name, "mara@example.com"}] = email.to
        assert email.subject == letter.subject
        assert email.html_body =~ ~s(lang="es" dir="ltr")
        assert email.html_body =~ "Gracias"
        assert email.text_body =~ "Gracias"
        assert email.text_body =~ "Mug"
        assert email.text_body =~ thing(world, :mug).number
      end)

      refute_email_sent()
    end

    test "is not confirmed again when its money is counted again" do
      world = kiln() |> sold(:mug) |> mails_go()
      {:ok, _order} = Counting.count(thing(world, :mug).id, site_id(world))

      assert ["confirm"] = world |> mails_go() |> sent()
    end

    test "is not confirmed once it is cancelled before the email left" do
      world = kiln() |> sold(:mug) |> changed(:mug, state: :ended) |> mails_go()
      assert [] = sent(world)
    end
  end

  describe "an order that is not paid" do
    test "by a buyer who pays by themself says so, with what is left to pay" do
      world =
        kiln()
        |> sold(:mug, paid: false)
        |> changed(:mug, payment_way: "offline:bank_transfer", payment_state: :awaiting)
        |> mails_go()

      assert ["wait"] = sent(world)

      assert_email_sent(fn email ->
        refute email.text_body =~ "{"
        assert email.text_body =~ "Still to pay: $50.00"
      end)
    end

    test "says nothing while the buyer is still at the provider" do
      assert [] = kiln() |> sold(:mug, paid: false) |> mails_go() |> letters()
    end
  end

  describe "the way of an order" do
    test "is told as it leaves and as it arrives" do
      world =
        kiln() |> sold(:mug) |> moves(:mug, "packed") |> moves(:mug, "shipped") |> mails_go()

      assert ["confirm", "shipped"] = world |> sent() |> Enum.sort()

      assert "delivered" in (world |> moves(:mug, "delivered") |> mails_go() |> sent())
    end

    test "waits a minute, so a step that is taken back tells nobody, and tells when it is true" do
      world = kiln() |> sold(:mug) |> moves(:mug, "packed") |> mails_go()
      world = moves(world, :mug, "shipped")
      Oban.drain_queue(queue: :commerce, with_recursion: true)
      assert [%{state: :waiting}] = letters(world, "shipped")

      world =
        act(
          world,
          "takes it back",
          &MishkaCommerce.step_order_back(now(&1, :mug), "shipped", as(&1))
        )

      assert [%{state: :skipped, reason: :no_longer}] =
               world |> assert_ok() |> mails_go() |> letters("shipped")

      assert [%{state: :sent, reason: nil}] =
               world |> moves(:mug, "shipped") |> mails_go() |> letters("shipped")
    end

    test "is told of money that went back, once for each time" do
      world = kiln() |> sold(:mug) |> gives_back(:mug, "10.00") |> mails_go()
      assert [%{state: :sent}] = letters(world, "refund")

      {:ok, _order} = Counting.count(thing(world, :mug).id, site_id(world))
      assert [_one] = world |> mails_go() |> letters("refund")

      world = world |> gives_back(:mug, "25.00") |> mails_go()
      assert [%{state: :sent}, %{state: :sent}] = letters(world, "refund")
    end
  end

  describe "a buyer" do
    test "is welcomed at the first order, only when they said yes" do
      world = kiln() |> customer(:mara, email: "mara@example.com")
      no = world |> sold(:mug) |> mails_go()
      assert [%{state: :skipped, reason: :no_consent}] = letters(no, "welcome")

      yes =
        world
        |> store(:matcha)
        |> person(:owner)
        |> shop_pages()
        |> customer(:yuki, email: "yuki@example.com")
        |> agrees(:yuki)
        |> sold(:bowl, email: "yuki@example.com")
        |> mails_go()

      assert [%{state: :sent, language: "ja"}] = letters(yes, "welcome")

      assert [_first] =
               yes |> sold(:second, email: "yuki@example.com") |> mails_go() |> letters("welcome")
    end

    test "is told of store credit they were given" do
      world = kiln() |> customer(:mara) |> credit(:mara, 1200) |> mails_go()

      assert [%{state: :sent}] = letters(world, "credit")
      assert_email_sent(fn email -> assert email.text_body =~ "$12.00" end)
    end

    test "confirms the address first, and is told once when the product is back" do
      world = kiln() |> live(:pot, sold_out_way: :tell_me) |> person(:visitor)
      id = variant(world, :pot).id

      act(world, "asks", fn world ->
        MishkaCommerce.tell_me_when_back(id, "ana@example.com", %{consent: true}, [
          {:context, %{commerce_visitor: "ana"}} | as(world)
        ])
      end)

      world = mails_go(world)
      assert ["backask"] = sent(world)

      assert_email_sent(fn %{text_body: text} ->
        assert text =~ "/shop/back-in-stock/"
      end)
    end
  end

  describe "an order of the test mode" do
    test "goes to nobody while the store has no test address, and never to its buyer" do
      world = kiln() |> sold(:mug) |> changed(:mug, test: true) |> mails_go()

      assert [%{state: :skipped, reason: :no_test_address, to: nil, name: nil}] =
               letters(world, "confirm")

      refute_email_sent()
    end

    test "goes to the test address of the store, marked" do
      world =
        kiln()
        |> setting("commerce.emails.test_address", "tests@example.com")
        |> sold(:mug, email: "mara@example.com")
        |> changed(:mug, test: true)
        |> mails_go()

      assert [%{state: :sent, test: true}] = letters(world, "confirm")

      assert_email_sent(fn email ->
        refute email.html_body =~ "mara@example.com"
        assert [{_name, "tests@example.com"}] = email.to
        assert email.subject =~ "[Test]"
        assert email.text_body =~ "This is a test. No order was made."
      end)
    end
  end

  test "a buyer without an address gets nothing, and the store sees why" do
    world = kiln() |> sold(:mug) |> changed(:mug, email: nil) |> mails_go()
    assert [%{state: :skipped, reason: :no_address}] = letters(world, "confirm")
  end

  test "the shelf of a product that nobody asked for writes to nobody" do
    assert [] = kiln() |> live(:pot) |> Shelf.stocked(:pot, 3) |> mails_go() |> letters()
  end
end
