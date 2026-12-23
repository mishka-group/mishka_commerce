# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.MergeTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers

  alias MishkaCommerce.{Amount, Buyers}
  alias MishkaCommerce.Buyers.{Address, CustomerEvent, CustomerNote, Merge}
  alias MishkaCommerce.Events

  defp two(world) do
    world
    |> customer(:mara,
      tags: ["Cafe"],
      address: %{line1: "1 First", default_ship: true},
      credit: 500
    )
    |> customer(:old_mara,
      phone: "+1 503",
      tags: ["cafe", "Press"],
      address: %{line1: "2 Second", default_ship: true, default_bill: true},
      credit: 700,
      note: "Moved house"
    )
  end

  defp shop, do: world() |> store(:kiln) |> person(:owner) |> two()

  defp merge(world, facts \\ %{}) do
    MishkaCommerce.merge_customer(
      thing(world, :mara),
      thing(world, :old_mara).id,
      facts,
      as(world)
    )
  end

  defp rows(world, resource, name) do
    resource
    |> Ash.read!(tenant: site_id(world), authorize?: false)
    |> Enum.filter(&(&1.customer_id == thing(world, name).id))
  end

  test "everything moves to the one who stays, and the old link still finds them" do
    world = shop()

    assert [
             %{key: :addresses, count: 1},
             %{key: :notes, count: 1},
             %{key: :tags, count: 2},
             %{key: :credit, count: 1, amount: seven},
             %{key: :discounts, count: 0},
             %{key: :orders, count: 0}
           ] = Merge.moves(thing(world, :old_mara), as(world))

    assert Amount.plain(seven) == "7.00"

    world = world |> act("merges", &merge/1, keep: :mara) |> assert_ok()

    assert %{phone: "+1 503", tags: ["Cafe", "Press"], credit: credit, notes_count: 1} =
             known(world, :mara, [:credit, :notes_count])

    assert Amount.plain(credit) == "12.00"

    addresses = rows(world, Address, :mara)
    assert Enum.sort(Enum.map(addresses, & &1.line1)) == ["1 First", "2 Second"]
    assert [%{line1: "1 First"}] = Enum.filter(addresses, & &1.default_ship)
    assert [%{line1: "2 Second"}] = Enum.filter(addresses, & &1.default_bill)

    for resource <- [Address, CustomerNote, CustomerEvent],
        do: assert(rows(world, resource, :old_mara) == [])

    assert known(world, :old_mara, [:has_credit]).has_credit == false

    old = known(world, :old_mara)
    assert old.merged_into_id == thing(world, :mara).id

    assert Enum.sort(Buyers.ids(thing(world, :mara))) ==
             Enum.sort([thing(world, :mara).id, old.id])

    assert [_only_one] = MishkaCommerce.list_customers!(as(world))

    {:ok, same} = Buyers.enter(%{email: old.email}, site_id(world))
    assert same.id == thing(world, :mara).id
  end

  test "the email and the name can be the other's, and neither is lost" do
    world = shop()
    [mara, old] = [thing(world, :mara), thing(world, :old_mara)]

    world =
      world |> act("merges", &merge(&1, %{email_of: :other, name_of: :other}), keep: :mara)

    assert {known(world, :mara).email, known(world, :mara).name} == {old.email, old.name}

    assert {known(world, :old_mara).email, known(world, :old_mara).name} ==
             {mara.email, mara.name}
  end

  test "the account goes with the one who has one, and of two the first stays" do
    world = shop() |> account(:her, email: :old_mara) |> signs_in(:old_mara) |> person(:owner)
    world = act(world, "merges", &merge/1, keep: :mara)
    %{id: her_id} = world |> account(:her) |> person()
    assert known(world, :mara).user_id == her_id

    world =
      shop()
      |> account(:one, email: :mara)
      |> signs_in(:mara)
      |> account(:two, email: :old_mara)
      |> signs_in(:old_mara)
      |> person(:owner)
      |> act("merges", &merge/1, keep: :mara)
      |> assert_ok()

    assert known(world, :mara).user_id == person(account(world, :one)).id
    assert MishkaCommerce.my_addresses!(as(account(world, :two))) == []
  end

  test "a block is never merged away, and the newest answer about news counts" do
    world =
      shop()
      |> act("blocks", &MishkaCommerce.block_customer(thing(&1, :old_mara), "Fraud", as(&1)))
      |> agrees(:old_mara)
      |> agrees(:mara)

    no = answer_of(world, :old_mara)

    world =
      world
      |> act("takes it back", &MishkaCommerce.withdraw_consent(no, as(&1)))
      |> assert_ok()
      |> refresh(:old_mara)
      |> act("merges", &merge/1, keep: :mara)
      |> assert_ok()

    assert %{blocked: true, block_reason: "Fraud"} = known(world, :mara)
    refute Buyers.agreed?(thing(world, :mara), :email)
    assert answer_of(world, :old_mara) == nil
  end

  test "a merge is final and a second one is refused" do
    world = act(shop(), "merges", &merge/1, keep: :mara)

    world
    |> assert_unchanged(&act(&1, "merges again", fn world -> merge(world) end))
    |> assert_refused("merged into another")
    |> act("tags the old one", &MishkaCommerce.tag_customer(thing(&1, :old_mara), "x", as(&1)))
    |> assert_refused("merged into another")
  end

  test "one merged earlier follows on, so no link is lost" do
    world = act(shop(), "merges", &merge/1, keep: :mara)
    world = customer(world, :third)

    act(world, "merges on", fn world ->
      MishkaCommerce.merge_customer(thing(world, :third), thing(world, :mara).id, as(world))
    end)
    |> assert_ok()

    assert known(world, :old_mara).merged_into_id == thing(world, :third).id
  end

  test "who cannot be merged" do
    world = shop() |> store(:matcha) |> person(:owner) |> customer(:other) |> store(:kiln)
    world = world |> person(:owner) |> customer(:gone)
    Ash.Seed.update!(thing(world, :gone), %{erased_at: DateTime.utc_now()})

    for {name, why} <- [
          {:mara, "with themself"},
          {:other, "not customers of one store"},
          {:gone, "erased person cannot be merged"}
        ] do
      world
      |> assert_unchanged(
        &act(&1, "merges #{name}", fn world ->
          MishkaCommerce.merge_customer(thing(world, :mara), thing(world, name).id, as(world))
        end)
      )
      |> assert_refused(why)
    end
  end

  describe "the plugins are asked first" do
    test "one that refuses stops it with its own words, and nothing moved" do
      shop()
      |> answer(Events.customer_before_merge(), fn %{customer: kept, other: other} ->
        {:refuse, "#{other.name} has points that #{kept.name} would lose."}
      end)
      |> assert_unchanged(&act(&1, "merges", fn world -> merge(world) end))
      |> assert_refused("has points")
    end

    @tag :capture_log
    test "one that breaks stops it too" do
      shop()
      |> answer(Events.customer_before_merge(), fn _payload -> raise "no" end)
      |> assert_unchanged(&act(&1, "merges", fn world -> merge(world) end))
      |> assert_refused("nothing was done")
    end

    test "nobody is asked about two who cannot be merged" do
      shop()
      |> answer(Events.customer_before_merge(), fn _payload -> {:refuse, "Asked."} end)
      |> act("with themself", fn world ->
        MishkaCommerce.merge_customer(thing(world, :mara), thing(world, :mara).id, as(world))
      end)
      |> assert_refused("with themself")
    end
  end

  test "when a part of it fails, nothing has moved" do
    world = shop()
    Ash.Seed.update!(profile(world), %{currency: "EUR", goal: nil})

    # The credit of both is in the old currency, and no line in it can be added to the one who stays.
    world
    |> assert_unchanged(&act(&1, "merges", fn world -> merge(world) end))
    |> assert_refused("currency the store had before")
  end
end
