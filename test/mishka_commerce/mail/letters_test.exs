# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.LettersTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Buyers, Mail, Sales}
  import MishkaCommerce.Test.Storefront, only: [shop_pages: 1, shop_pages: 2]
  import Swoosh.TestAssertions

  alias Ash.ForbiddenField
  alias MishkaCommerce.Mail
  alias MishkaCommerce.Mail.Letter
  alias MishkaCommerce.Store.Mailboxes

  @storefront ["admin:dashboard:commerce:storefront"]

  defp kiln, do: world() |> store(:kiln) |> person(:owner) |> shop_pages()
  defp sold_one(world), do: world |> sold(:mug, email: "mara@example.com") |> mails_go()
  defp confirmed(world), do: world |> letters("confirm") |> hd()

  defp again(world, letter) do
    act(
      world,
      "sends it again",
      &MishkaCommerce.send_letter_again(%{letter_id: letter.id}, as(&1))
    )
  end

  describe "send again" do
    test "writes to the address the order has by now, and two presses send one" do
      world = sold_one(kiln())
      first = confirmed(world)
      Ash.Seed.update!(now(world, :mug), %{email: "mara.new@example.com"})

      world = world |> again(first) |> again(first) |> assert_ok() |> mails_go()

      assert [%{id: id}, %{state: :sent, again_of: id, to: to}] = letters(world, "confirm")
      assert to_string(to) == "mara.new@example.com"
      assert [_, _, %{state: :sent}] = world |> again(first) |> mails_go() |> letters("confirm")
    end

    test "writes to nobody once the buyer is erased" do
      world = sold_one(kiln())
      first = confirmed(world)
      Ash.Seed.update!(now(world, :mug), %{email: nil})

      world = world |> again(first) |> mails_go()
      assert [_first, %{state: :skipped, reason: :no_address}] = letters(world, "confirm")
    end

    test "is not for who may see neither orders nor customers, nor for another store" do
      world = sold_one(kiln())
      letter = confirmed(world)

      world |> person(:writer, @storefront) |> again(letter) |> assert_refused("forbidden")
      world |> store(:tea) |> person(:owner) |> again(letter) |> assert_refused("cannot be sent")
    end
  end

  describe "who sees what" do
    test "who keeps the storefront sees that an email went, and not to whom" do
      world = kiln() |> sold_one() |> person(:writer, @storefront)

      letters = MishkaCommerce.list_letters!(as(world))
      assert %{state: :sent} = letter = Enum.find(letters, &(&1.email == "confirm"))

      assert %ForbiddenField{} = letter.to
      assert %ForbiddenField{} = letter.name

      looks_for = Ash.Query.filter_input(Letter, %{to: %{eq: "mara@example.com"}})
      assert [] = Ash.read!(looks_for, as(world))
      assert [%{to: to} | _more] = Ash.read!(looks_for, as(person(world, :owner)))
      assert to_string(to) == "mara@example.com"
    end

    test "a packer sees no emails, and no store sees another's" do
      world = sold_one(kiln())

      assert [] = world |> person(:packer) |> as() |> MishkaCommerce.list_letters!()
      assert [] = world |> store(:tea) |> person(:owner) |> as() |> MishkaCommerce.list_letters!()
    end
  end

  describe "what a provider hears later" do
    test "is written into the letter it was about, in its store alone" do
      world = sold_one(kiln())
      letter = Ash.Seed.update!(confirmed(world), %{message_id: "m-1"})

      assert :unknown = world |> store(:tea) |> site_id() |> Mail.heard("m-1", :bounced)
      assert :ok = Mail.heard(site_id(world), "m-1", :opened)
      assert %{state: :sent, opened_at: %DateTime{}} = confirmed(world)
      assert :ok = Mail.heard(site_id(world), "m-1", :bounced)
      assert %{id: id, state: :bounced, reason: :came_back} = confirmed(world)
      assert id == letter.id
    end

    test "a mark as spam stops the adverts, and no email about an order" do
      world =
        kiln() |> customer(:mara, email: "mara@example.com") |> agrees(:mara) |> sold_one()

      Ash.Seed.update!(confirmed(world), %{message_id: "m-1"})
      assert :ok = Mail.heard(site_id(world), "m-1", :complained)

      facts = %{once: "cart", customer_id: thing(world, :mara).id, link: "https://shop.example/c"}
      {:ok, _letter} = Mail.post(site_id(world), "cart1", facts)
      world = world |> sold(:second, email: "mara@example.com") |> mails_go()

      assert [%{state: :skipped, reason: reason}] = letters(world, "cart1")
      assert reason in [:stopped, :no_consent]
      assert [_one, %{state: :sent}] = letters(world, "confirm")
    end
  end

  test "the stop link of an advert stops the next one in one press" do
    world = kiln() |> customer(:mara, email: "mara@example.com") |> agrees(:mara)
    facts = %{customer_id: thing(world, :mara).id, link: "https://shop.example/c"}
    {:ok, _letter} = Mail.post(site_id(world), "cart1", Map.put(facts, :once, "one"))
    world = mails_go(world)
    assert [%{state: :sent}] = letters(world, "cart1")

    assert_email_sent(fn email ->
      ["", key] =
        Regex.run(~r{/stop/([^?>]+)}, email.headers["List-Unsubscribe"]) |> List.replace_at(0, "")

      assert key == Mailboxes.key("mara@example.com", site_id(world))
    end)

    assert :ok =
             MishkaCommerce.stop_emails(Mailboxes.key("mara@example.com", site_id(world)),
               tenant: site_id(world)
             )

    {:ok, _letter} = Mail.post(site_id(world), "cart2", Map.put(facts, :once, "two"))
    world = mails_go(world)
    assert [%{state: :skipped, reason: reason}] = letters(world, "cart2")
    assert reason in [:stopped, :no_consent]
  end

  test "an email somebody must be able to stop waits for the page that stops it, one of an order does not" do
    world =
      kiln()
      |> shop_pages(without: ["commerce:stop_link"])
      |> customer(:mara, email: "mara@example.com")
      |> agrees(:mara)

    facts = %{once: "one", customer_id: thing(world, :mara).id, link: "https://shop.example/c"}
    {:ok, _letter} = Mail.post(site_id(world), "cart1", facts)

    assert [%{state: :skipped, reason: :no_stop_page}] = world |> mails_go() |> letters("cart1")
    assert %{state: :sent} = world |> sold_one() |> confirmed()
  end

  test "the button of an email leads to the page of the site" do
    kiln() |> sold(:mug, email: "mara@example.com", language: "en") |> mails_go()
    assert_email_sent(fn email -> assert email.text_body =~ "/shop/order/" end)
  end

  test "an erased address takes its letters with it" do
    world = sold_one(kiln())
    assert :ok = Mail.forget("Mara@example.com", site_id(world))
    assert [] = letters(world)
  end

  test "a store without a mailer says so, and the letter can be sent again" do
    world = kiln()
    {:ok, _set} = MishkaCmsCore.Settings.put("mailer.provider", "smtp", site_id: site_id(world))

    assert [%{state: :failed, reason: :not_configured}] =
             world |> sold_one() |> letters("confirm")
  end
end
