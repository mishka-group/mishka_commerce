# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.SegmentTest do
  @moduledoc "Who is in a segment, who may know it, and what hears of it."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers
  import MishkaCommerce.Test.Offers

  alias MishkaCommerce.Buyers.{Consent, Customer, Segment, SegmentFile, SegmentMember, Segments}
  alias MishkaCommerce.Test

  @joined "commerce:segment:joined"
  @left "commerce:segment:left"

  setup do
    world =
      world()
      |> store(:kiln)
      |> person(:owner)
      |> customer(:mara, tags: ["Studio", "wholesale"])
      |> customer(:finn, tags: ["market"])
      |> customer(:ada)
      |> agrees(:mara)
      |> agrees(:ada)

    %{world: world}
  end

  defp now(world, conditions) do
    rows =
      for {field, op, value} <- conditions,
          do: %{"field" => field, "op" => op, "value" => value}

    rows |> Segments.count(site_id(world)) |> Map.fetch!(:now)
  end

  defp saves(world, name, conditions) do
    facts = %{name: name, conditions: conditions}
    act(world, "saves a segment", &MishkaCommerce.create_segment(facts, as(&1)), keep: :saved)
  end

  defp has(tag), do: %{"field" => "tag", "op" => "has", "value" => tag}

  describe "who fits" do
    test "a tag, whatever its letters, and not having it", %{world: world} do
      assert now(world, [{"tag", "has", "STUDIO"}]) == 1
      assert now(world, [{"tag", "has", "stud"}]) == 0
      assert now(world, [{"tag", "not", "studio"}]) == 2
    end

    test "emails, an account, and all of them together", %{world: world} do
      world = world |> account(:me, email: :ada) |> signs_in(:ada) |> person(:owner)
      assert now(world, [{"mail", "is", "yes"}]) == 2
      assert now(world, [{"mail", "is", "no"}]) == 1
      assert now(world, [{"guest", "is", "yes"}]) == 2
      assert now(world, [{"mail", "is", "yes"}, {"guest", "is", "no"}]) == 1
      assert now(world, [{"mail", "is", "yes"}, {"tag", "has", "studio"}]) == 1
    end

    test "nobody for a field that is gone, for no condition, and in another store", %{
      world: world
    } do
      assert now(world, [{"my_shop.points", "over", 3}]) == 0
      assert now(world, []) == 0
      assert world |> store(:matcha) |> now([{"mail", "is", "no"}]) == 0
    end

    test "a value that looks like SQL is a value", %{world: world} do
      for text <- ["' OR 1=1 --", "%", "\\", "$1", "studio' "],
          do: assert(now(world, [{"tag", "has", text}]) == 0)
    end

    test "not somebody who was merged away", %{world: world} do
      world
      |> act(
        "merges",
        &MishkaCommerce.merge_customer(thing(&1, :mara), thing(&1, :ada).id, as(&1))
      )
      |> assert_ok()
      |> tap(&assert(now(&1, [{"mail", "is", "yes"}]) == 1))
    end

    test "many segments are counted in one query", %{world: world} do
      lists = for n <- 1..10, do: [has("tag#{n}")]
      assert_queries(world, 1, &tap(&1, fn w -> Segments.counts(lists, site_id(w)) end))
    end
  end

  describe "saving one" do
    test "needs a name of its own and one to three conditions that say something", %{world: world} do
      world = world |> saves("Studios", [has("Studio")]) |> assert_ok()
      saves(world, "Studios", [has("Studio")]) |> assert_refused("already")
      saves(world, "", [has("Studio")]) |> assert_refused("required")
      saves(world, "None", []) |> assert_refused("one to three")
      saves(world, "Four", List.duplicate(has("a"), 4)) |> assert_refused()
      saves(world, "Blank", [has(" ")]) |> assert_refused("another look")

      for wrong <- [%{"field" => "age", "op" => "is", "value" => 3}, %{"value" => 3}, %{}],
          do: world |> saves("Wrong", [wrong]) |> assert_refused("another look")
    end

    test "is for who may see customers, and so is every number and name of it", %{world: world} do
      world = segment(world, :studios, [{"tag", "has", "Studio"}])
      seller = person(world, :seller, ["admin:dashboard:commerce:discount"])

      seller |> saves("Mine", [has("a")]) |> assert_forbidden()
      assert {:ok, []} = MishkaCommerce.list_segments(as(seller))

      id = thing(world, :studios).id
      assert {:error, _} = Ash.get(SegmentFile, id, tenant: site_id(world), actor: person(seller))

      assert Segments.names(site_id(world)) == [{"Studios", id}]
    end

    test "one a discount is for is not deleted, and one nobody needs is, without its buyers", %{
      world: world
    } do
      world =
        world
        |> segment(:studios, [{"tag", "has", "Studio"}])
        |> discount(:spring, segment_id: nil)

      studios = thing(world, :studios)

      {:ok, _} =
        MishkaCommerce.update_discount(
          thing(world, :spring),
          %{segment_id: studios.id},
          as(world)
        )

      removes = &MishkaCommerce.remove_segment(studios, as(&1))
      world = world |> act("deletes it", removes) |> assert_refused("only for this segment")

      world = again(world, :spring)
      MishkaCommerce.update_discount!(thing(world, :spring), %{segment_id: nil}, as(world))
      world |> act("deletes it", removes) |> assert_ok()
      assert length(MishkaCommerce.list_customers!(as(world))) == 3
    end
  end

  describe "a discount for a segment" do
    test "works for who is in it at that moment, and for nobody once it is gone", %{world: world} do
      world = segment(world, :studios, [{"tag", "has", "Studio"}])
      studios = thing(world, :studios)
      world = discount(world, :spring, code: "STUDIO10", segment_id: studios.id)

      assert price(world, "STUDIO10", by: :mara).off_minor == 480
      assert price(world, "STUDIO10", by: :finn).why_not.reason == :not_yours
      assert price(world, "STUDIO10").why_not.reason == :not_yours

      MishkaCommerce.tag_customer!(thing(world, :finn), "studio", as(world))
      assert price(world, "STUDIO10", by: :finn).off_minor == 480

      Ash.Seed.update!(thing(again(world, :spring), :spring), %{segment_id: Ash.UUID.generate()})
      assert price(world, "STUDIO10", by: :mara).why_not.reason == :not_yours
    end
  end

  describe "who joined and who left" do
    defp members(world) do
      SegmentMember
      |> Ash.read!(tenant: site_id(world), authorize?: false)
      |> Enum.map(& &1.customer_id)
      |> Enum.sort()
    end

    defp ids(world, names), do: names |> Enum.map(&thing(world, &1).id) |> Enum.sort()

    defp keeps(world),
      do: act(world, "counts again", &Segments.keep(thing(&1, :studios)), keep: :studios)

    test "is told once each, and the first count tells nothing", %{world: world} do
      world =
        world
        |> hear(@joined)
        |> hear(@left)
        |> segment(:studios, [{"tag", "has", "Studio"}])
        |> keeps()

      assert members(world) == ids(world, [:mara])
      refute_receive {:heard, @joined, _payload, _site}, 50

      MishkaCommerce.tag_customer!(thing(world, :finn), "Studio", as(world))
      MishkaCommerce.untag_customer!(thing(world, :mara), "Studio", as(world))
      world = keeps(world)

      assert members(world) == ids(world, [:finn])
      mara = thing(world, :mara).id
      finn = thing(world, :finn).id

      world
      |> assert_told(@joined, &(&1.customer_id == finn and &1.segment.name == "Studios"))
      |> assert_told(@left, &(&1.customer_id == mara))
      |> keeps()
      |> tap(&assert(members(&1) == [finn]))
    end

    test "a merge leaves one member", %{world: world} do
      world
      |> segment(:studios, [{"mail", "is", "yes"}])
      |> keeps()
      |> tap(&assert(length(members(&1)) == 2))
      |> act(
        "merges",
        &MishkaCommerce.merge_customer(thing(&1, :mara), thing(&1, :ada).id, as(&1))
      )
      |> assert_ok()
      |> tap(&assert(members(&1) == ids(&1, [:mara])))
    end

    test "a job fills a new one and keeps the others", %{world: world} do
      world = saves(world, "Studios", [has("Studio")])
      assert_job(world, MishkaCommerce.Buyers.Workers.RefreshSegment)

      AshOban.Test.schedule_and_run_triggers(Segment, actor: nil)
      assert members(world) == ids(world, [:mara])
    end
  end

  # Buyers with a yes to email, as rows: only their number matters.
  defp many(world, count) do
    opts = [tenant: site_id(world)]

    buyers =
      for n <- 1..count,
          do: %{site_id: site_id(world), name: "Buyer #{n}", email: "buyer#{n}@example.com"}

    yes = %{site_id: site_id(world), kind: :email, agreed: true, source: :checkout}
    buyers = Ash.Seed.seed!(Customer, buyers, opts)
    Ash.Seed.seed!(Consent, Enum.map(buyers, &Map.put(yes, :customer_id, &1.id)), opts)
    world
  end

  test "the file has everybody, read a thousand at a time", %{world: world} do
    world = world |> many(1_100) |> segment(:readers, [{"mail", "is", "yes"}])
    row = Ash.get!(SegmentFile, thing(world, :readers).id, as(world))
    {{:ok, file}, most} = Test.most_rows(fn -> SegmentFile.file(row) end)

    assert length(String.split(file.body, "\r\n", trim: true)) == 1 + 1_100 + 2
    assert file.body =~ "buyer1@example.com" and file.body =~ "buyer1100@example.com"
    assert most <= 1_000
  end

  test "the file has who agreed to email, and nobody else", %{world: world} do
    world = segment(world, :mail, [{"tag", "not", "nothing"}])
    file = Ash.get!(SegmentFile, thing(world, :mail).id, as(world))
    {:ok, %{body: body, filename: name}} = SegmentFile.file(file)

    assert body =~ thing(world, :mara).email
    refute body =~ thing(world, :finn).email
    assert name == "segment-mail.csv"
  end
end
