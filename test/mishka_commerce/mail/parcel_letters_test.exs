# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.ParcelLettersTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Catalogue, Mail, Parcels, Sales}
  import MishkaCommerce.Test.Stock, except: [ship: 4]
  import MishkaCommerce.Test.Storefront, only: [shop_pages: 1]

  alias MishkaCommerce.Mail.{BehindLink, LinkSource, ParcelTrack}

  @pickup %{
    key: "pickup:0190a5b0-0000-7000-8000-000000000001",
    kind: "pickup",
    name: "Pick up",
    pickup_point_id: "0190a5b0-0000-7000-8000-000000000001",
    pickup: %{name: "The shop", address: "1 Clay Lane", hours: "9 to 5"}
  }

  defp kiln do
    world()
    |> store(:kiln)
    |> person(:owner)
    |> shop_pages()
    |> live(:mug)
    |> live(:bowl)
    |> stocked(:mug, 10)
    |> stocked(:bowl, 10)
    |> person(:packer)
  end

  defp two(world), do: bought(world, :both, mug: 1, bowl: 2)

  defp texts(world, email) do
    subjects = for letter <- letters(world, email), do: letter.subject
    for %{subject: subject, text_body: text} <- mailbox(), subject in subjects, do: text
  end

  defp mailbox do
    receive do
      {:email, email} -> [email | mailbox()]
    after
      0 -> []
    end
  end

  test "each parcel is written about once, with what is in it and its number" do
    world =
      kiln()
      |> two()
      |> packs(:first, :both, pieces: [mug: 1])
      |> does(:track, :first, %{tracking_number: "AA11", carrier_name: "Fast Post"})
      |> packs(:rest, :both)
      |> does(:hand_over, :first)
      |> mails_go()

    assert [text] = texts(world, "shipped")
    assert text =~ "AA11"
    assert text =~ "Fast Post"
    assert text =~ "1 of 2"
    refute text =~ "2 x"

    world = world |> does(:hand_over, :rest) |> mails_go() |> mails_go()
    assert [_first, _second] = letters(world, "shipped")
    assert [second] = texts(world, "shipped")
    assert second =~ "2 of 2"
    refute second =~ "AA11"
    assert letters(world, "delivered") == []

    world = world |> does(:arrive, :first) |> does(:arrive, :rest) |> mails_go()
    assert [_once] = letters(world, "delivered")
  end

  test "one that is taken back before its email went tells nobody" do
    world =
      kiln()
      |> bought(:order, mug: 1)
      |> packs(:first, :order)
      |> does(:hand_over, :first)
      |> does(:take_back, :first)
      |> mails_go()

    assert Enum.filter(letters(world, "shipped"), &(&1.state == :sent)) == []
  end

  test "one the buyer fetches has its code in the email, and no other letter" do
    world =
      kiln()
      |> bought(:order, [mug: 1], delivery: @pickup)
      |> packs(:first, :order)
      |> mails_go()

    %{code: code} = parcel(world, :first)
    assert [ready] = texts(world, "pickready")
    assert ready =~ code

    world = world |> does(:give, :first, %{code: code}) |> mails_go()
    assert letters(world, "shipped") == []
  end

  describe "behind the link of an email" do
    test "stand the parcels that left, in words alone" do
      world =
        kiln()
        |> two()
        |> packs(:first, :both, pieces: [mug: 1])
        |> does(:track, :first, %{tracking_number: "AA11", carrier_name: "Fast Post"})
        |> does(:hand_over, :first)
        |> mails_go()

      %{key: key} = world |> letters() |> Enum.find(&(&1.order_id == thing(world, :both).id))

      assert %LinkSource{parcels: [%ParcelTrack{} = one]} =
               LinkSource.read(%{
                 record: "commerce:order_link",
                 site_id: site_id(world),
                 params: %{"token" => key},
                 language: "en"
               })

      assert %{title: "Parcel 1", number: "AA11", courier: "Fast Post", state: "On its way"} = one
      assert [%{name: _name, quantity: "1"}] = one.lines
      assert Enum.map(one.stops, & &1.passed) == [true, true, false, false]

      %{ship_to: to, email: email} = order = now(world, :both)
      told = :erlang.term_to_binary(one)

      for secret <- [to_string(email), order.id, one_id(world) | Map.values(to || %{})],
          is_binary(secret) and byte_size(secret) > 2 do
        refute :binary.match(told, secret) != :nomatch
      end
    end

    test "stands the code and the place of one that waits" do
      world = kiln() |> bought(:order, [mug: 1], delivery: @pickup) |> packs(:first, :order)
      %{code: code} = parcel(world, :first)

      assert [%{code: ^code, place: "The shop, 1 Clay Lane", hours: "9 to 5", stops: []}] =
               world |> now(:order) |> ParcelTrack.of()

      assert BehindLink.where(now(world, :order)) =~ "ready"
    end

    defp one_id(world), do: thing(world, :first).id
  end
end
