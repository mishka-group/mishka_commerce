# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.HowDoYouLikeItTest do
  use MishkaCommerce.Test.EmailCase, plugin: MyShop.HowDoYouLikeIt, async: true
end

defmodule MyShop.PointsTest do
  use MishkaCommerce.Test.EmailWordCase, plugin: MyShop.Points, async: true
end

defmodule MyShop.TextingTest do
  use MishkaCommerce.Test.EmailChannelCase, plugin: MyShop.Texting, async: true
end

defmodule MishkaCommerce.Mail.PluginsTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Buyers, Mail, Sales}
  import Swoosh.TestAssertions

  alias MishkaCommerce.Mail

  defp kiln, do: world() |> store(:kiln) |> person(:owner)

  test "a plugin's email goes once, to who said yes, and stops with one press" do
    world =
      kiln()
      |> plug_in(MyShop.HowDoYouLikeIt)
      |> customer(:mara, email: "mara@example.com", name: "Mara")
      |> agrees(:mara)

    facts = %{once: "one", customer_id: thing(world, :mara).id, link: "https://shop.example/r/1"}
    for _twice <- 1..2, do: {:ok, _letter} = Mail.post(site_id(world), "my_shop.review", facts)
    world = mails_go(world)

    assert [%{state: :sent}] = letters(world, "my_shop.review")

    assert_email_sent(fn email ->
      assert email.text_body =~ "How do you like it, Mara?"
      assert email.text_body =~ "https://shop.example/r/1"
      assert "<http" <> _link = email.headers["List-Unsubscribe"]
      assert email.headers["List-Unsubscribe-Post"] == "List-Unsubscribe=One-Click"
    end)
  end

  test "a store without the plugin sends none of it" do
    assert {:error, :unknown_email} =
             kiln() |> site_id() |> Mail.post("my_shop.review", %{once: "one"})
  end

  test "a word of a plugin is filled for the buyer, and only where it is known" do
    world = kiln() |> plug_in(MyShop.Points)
    words = %{language: "en", heading: "Thank you", text: "You have {points} points now."}

    assert {:ok, _template} = Mail.Templates.write("confirm", words, as(world))
    assert {:error, _wrong} = Mail.Templates.write("shipped", words, as(world))

    world |> sold(:mug) |> mails_go()
    assert_email_sent(fn email -> assert email.text_body =~ "You have 1,200 points now." end)
  end

  describe "another way to send" do
    defp shipped(world, phone) do
      facts = %{once: "one", to: "mara@example.com", phone: phone, language: "en"}
      {:ok, _letter} = Mail.post(site_id(world), "shipped", facts)
      mails_go(world)
    end

    defp by_phone(world), do: Enum.find(letters(world, "shipped"), &(&1.channel == "my_shop.sms"))

    test "tells the buyer beside the email" do
      world = kiln() |> plug_in(MyShop.Texting) |> shipped("+1 555 0100")

      assert_received {:texted, %{plain: plain, phone: "+1 555 0100"}}
      assert plain =~ "parcel"
      assert %{state: :sent, message_id: "sms-" <> _id} = by_phone(world)
      assert_email_sent()
    end

    test "that refuses is final, and one that is down is tried again without the email" do
      refused = kiln() |> plug_in(MyShop.Texting) |> shipped("+1 555 0199")
      assert %{state: :failed, detail: "The number does not exist."} = by_phone(refused)

      down = world() |> store(:tea) |> person(:owner) |> plug_in(MyShop.Texting)
      down = shipped(down, "+1 555 0198")
      assert %{state: :waiting} = by_phone(down)
      assert Enum.any?(letters(down, "shipped"), &(&1.channel == "email" and &1.state == :sent))
    end
  end
end
