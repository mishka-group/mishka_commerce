# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.CustomerTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers

  require Ash.Query

  alias MishkaCmsCore.Test.Factory, as: Core
  alias MishkaCommerce.Buyers.{Address, Consent, Customer, CustomerEvent}

  defp shop, do: world() |> store(:kiln) |> person(:owner)
  defp add(world, facts), do: MishkaCommerce.create_customer(facts, as(world))

  defp history(world, name) do
    for %{kind: kind} <- MishkaCommerce.customer_history!(thing(world, name).id, as(world)),
        do: kind
  end

  describe "adding a customer" do
    test "the staff adds one with an address, a tag and a yes, and it says who and when" do
      email = Core.unique_email("Mara")

      world =
        shop()
        |> act(
          "adds Mara",
          &add(&1, %{
            name: "  Mara   Ellison ",
            email: "  #{String.upcase(email)} ",
            city: "Portland",
            country: "US",
            tag: " whole   sale ",
            agreed: true
          }),
          keep: :mara
        )
        |> assert_ok()
        |> assert_announced("customers", :created)

      assert %{name: "Mara Ellison", tags: ["whole sale"], city: "Portland", takes_emails: true} =
               mara = known(world, :mara, [:city, :takes_emails])

      assert mara.email == String.downcase(email)
      assert Enum.sort(history(world, :mara)) == [:added, :agreed]

      %{id: owner_id} = person(world)
      assert %{agreed: true, source: :staff, actor_id: ^owner_id} = yes = answer_of(world, :mara)
      assert yes.text_shown =~ "staff"
      assert %DateTime{} = yes.at
    end

    test "nobody is written down as saying yes unless it was ticked" do
      world =
        act(shop(), "adds", &add(&1, %{name: "Ivo", email: Core.unique_email("ivo")}), keep: :ivo)

      assert answer_of(world, :ivo) == nil
      refute known(world, :ivo, [:takes_emails]).takes_emails
    end

    test "an email is one customer of a store, in whatever letters" do
      world = customer(shop(), :mara)
      email = String.upcase(thing(world, :mara).email)

      world
      |> assert_unchanged(fn world ->
        act(world, "adds her again", &add(&1, %{name: "Mara", email: email}))
      end)
      |> assert_refused("customer you have already")
      |> store(:matcha)
      |> person(:owner)
      |> act("another store adds her", &add(&1, %{name: "Mara", email: email}))
      |> assert_ok()
    end

    test "what is typed is held to what it can be" do
      for {facts, why} <- [
            {%{name: ""}, "name is required"},
            {%{email: nil}, "email is required"},
            {%{email: "mara"}, "not an email"},
            {%{email: "a@b"}, "not an email"},
            {%{email: "a@b.com, c@d.com"}, "not an email"},
            {%{email: "a@b.com\nBcc: c@d.com"}, "not an email"},
            {%{email: String.duplicate("a", 250) <> "@b.com"}, "email"},
            {%{name: String.duplicate("a", 61)}, "name"},
            {%{tag: "one, two"}, "without commas"},
            {%{tag: "one; two"}, "without commas"},
            {%{tag: String.duplicate("a", 25)}, "24 letters"},
            {%{city: "Portland"}, "needed with a city"},
            {%{country: "US"}, "Add a city to keep the country."},
            {%{city: "Portland", country: "ZZ"}, "not a country"},
            {%{phone: String.duplicate("1", 33)}, "phone"}
          ] do
        good = %{name: "Mara", email: Core.unique_email("mara")}

        shop()
        |> assert_unchanged(fn world ->
          act(world, "adds with #{inspect(Map.keys(facts))}", &add(&1, Map.merge(good, facts)))
        end)
        |> assert_refused(why)
      end
    end

    test "what looks like code stays text" do
      name = "<script>alert(1)</script>"

      world =
        act(shop(), "adds", &add(&1, %{name: name, email: Core.unique_email("x")}), keep: :x)

      assert known(world, :x).name == name
    end
  end

  describe "changing a customer" do
    test "a save over a newer one is refused" do
      world = customer(shop(), :mara)
      old = thing(world, :mara)

      world
      |> act("saves", &MishkaCommerce.update_customer(old, %{phone: "+1 503"}, as(&1)))
      |> assert_ok()
      |> act("saves over it", &MishkaCommerce.update_customer(old, %{phone: "+1 504"}, as(&1)))
      |> assert_refused("StaleRecord")
      |> act("blocks an old row", &MishkaCommerce.block_customer(old, "Fraud", as(&1)))
      |> assert_refused("StaleRecord")
    end

    test "two people who tag at once both succeed, and one tag is there once" do
      world = customer(shop(), :mara, tags: ["Cafe"])
      old = thing(world, :mara)
      tag = fn tag -> &MishkaCommerce.tag_customer(old, tag, as(&1)) end

      world =
        world
        |> act("tags", tag.("wholesale"))
        |> assert_ok()
        |> act("tags the old row", tag.("press"))
        |> assert_ok()
        |> act("tags again", tag.("WHOLESALE"))
        |> assert_ok()

      assert known(world, :mara).tags == ["Cafe", "wholesale", "press"]

      world = act(world, "untags", &MishkaCommerce.untag_customer(old, "wholesale", as(&1)))
      assert known(world, :mara).tags == ["Cafe", "press"]
    end

    test "a customer has twenty tags at most" do
      world = customer(shop(), :mara, tags: Enum.map(1..20, &"tag #{&1}"))

      world
      |> act("one more", &MishkaCommerce.tag_customer(thing(&1, :mara), "more", as(&1)))
      |> assert_refused("20 at most")
    end

    test "a block asks why, and lifting it leaves the rest as it was" do
      world =
        shop()
        |> customer(:mara, tags: ["Cafe"])
        |> act("blocks", &MishkaCommerce.block_customer(thing(&1, :mara), " ", as(&1)))
        |> assert_refused("block_reason is required")
        |> act(
          "blocks",
          &MishkaCommerce.block_customer(thing(&1, :mara), "Two chargebacks", as(&1)),
          keep: :mara
        )
        |> assert_ok()

      assert %{blocked: true, block_reason: "Two chargebacks"} = known(world, :mara)

      world = act(world, "lifts it", &MishkaCommerce.unblock_customer(thing(&1, :mara), as(&1)))
      assert %{blocked: false, block_reason: nil, tags: ["Cafe"]} = known(world, :mara)
      assert [:unblocked, :blocked | _] = history(world, :mara)
    end

    test "no tax asks why, and a tax number is kept as papers write it" do
      world =
        shop()
        |> customer(:mara)
        |> act("no reason", &MishkaCommerce.stop_customer_tax(thing(&1, :mara), "", as(&1)))
        |> assert_refused("no_tax_reason is required")
        |> act("stops", &MishkaCommerce.stop_customer_tax(thing(&1, :mara), "Charity", as(&1)),
          keep: :mara
        )
        |> act(
          "number",
          &MishkaCommerce.set_customer_tax_number(thing(&1, :mara), " de 1 ", as(&1)),
          keep: :mara
        )

      assert %{no_tax: true, no_tax_reason: "Charity", tax_number: "DE 1"} = known(world, :mara)
      world = act(world, "again", &MishkaCommerce.charge_customer_tax(thing(&1, :mara), as(&1)))
      assert %{no_tax: false, no_tax_reason: nil} = known(world, :mara)
    end

    test "the email of somebody with an account is theirs to change" do
      world = shop() |> customer(:mara) |> account(:me, email: :mara) |> signs_in(:mara)
      new = %{email: Core.unique_email("new")}

      world
      |> person(:owner)
      |> act("changes it", &MishkaCommerce.update_customer(thing(&1, :mara), new, as(&1)))
      |> assert_refused("theirs to change")
      |> customer(:guest)
      |> act("a guest's", &MishkaCommerce.update_customer(thing(&1, :guest), new, as(&1)))
      |> assert_ok()
    end

    test "nothing is left to change of an erased person" do
      world = customer(shop(), :mara)
      erased = Ash.Seed.update!(thing(world, :mara), %{erased_at: DateTime.utc_now(), email: nil})
      world = thing(world, :mara, erased)

      for {what, step} <- [
            {"tags", &MishkaCommerce.tag_customer(erased, "x", as(&1))},
            {"blocks", &MishkaCommerce.block_customer(erased, "x", as(&1))},
            {"notes", &MishkaCommerce.note_customer(erased.id, "x", as(&1))},
            {"agrees", &MishkaCommerce.give_consent(erased.id, :email, as(&1))},
            {"gives credit",
             &MishkaCommerce.change_credit_by_hand(
               erased.id,
               %{amount: Money.new(:USD, 5), reason: "x", source: :gift},
               as(&1)
             )}
          ] do
        world
        |> assert_unchanged(&act(&1, what, step))
        |> assert_refused("was erased")
      end
    end
  end

  describe "who may" do
    test "only a person with the customers permission reads and writes them" do
      world = customer(shop(), :mara)

      for {who, holds} <- [clerk: ["admin:dashboard:commerce:order"], nobody: nil] do
        world = person(world, who, holds)

        world
        |> act("lists", &MishkaCommerce.list_customers!(as(&1)))
        |> tap(&assert &1.last == [])
        |> act("adds", &add(&1, %{name: "X", email: Core.unique_email("x")}))
        |> assert_forbidden()
        |> act("tags", &MishkaCommerce.tag_customer(thing(&1, :mara), "x", as(&1)))
        |> assert_forbidden()
      end

      world
      |> person(:visitor)
      |> act("lists", &MishkaCommerce.list_customers!(as(&1)))
      |> tap(&assert &1.last == [])
    end

    test "a system's action is nobody's" do
      world = customer(shop(), :mara)
      mara = thing(world, :mara)

      for {what, step} <- [
            {"enters",
             &(Customer
               |> Ash.Changeset.for_create(:system_enter, %{email: "a@b.com"}, as(&1))
               |> Ash.create())},
            {"claims",
             &(mara
               |> Ash.Changeset.for_update(:system_claim, %{user_id: person(&1).id}, as(&1))
               |> Ash.update())},
            {"writes history",
             &(CustomerEvent
               |> Ash.Changeset.for_create(
                 :system_write,
                 %{customer_id: mara.id, kind: :added},
                 as(&1)
               )
               |> Ash.create())}
          ] do
        world |> act(what, step) |> assert_forbidden()
      end
    end

    test "a store sees nothing of the other's, by any way in" do
      email = Core.unique_email("mara")

      world =
        shop()
        |> customer(:mara, email: email, address: %{}, credit: 500, note: "Kiln's own")
        |> agrees(:mara)
        |> store(:matcha)
        |> person(:owner)
        |> customer(:other_mara, email: email)

      mara = thing(world, :mara)
      other = thing(world, :other_mara)

      assert [%{id: id}] = MishkaCommerce.list_customers!(as(world))
      assert id == other.id
      assert Ash.count!(Customer, as(world)) == 1

      listed = Ash.Query.for_read(Customer, :list, %{}, as(world))
      assert listed |> Ash.Query.filter(id == ^mara.id) |> Ash.read!() == []
      assert listed |> Ash.Query.filter(found_by(text: "kiln")) |> Ash.read!() == []

      for step <- [
            &MishkaCommerce.get_customer(mara.id, as(&1)),
            &MishkaCommerce.tag_customer(mara, "x", as(&1)),
            &MishkaCommerce.note_customer(mara.id, "x", as(&1)),
            &MishkaCommerce.add_address(mara.id, %{city: "X", country: "US"}, as(&1)),
            &MishkaCommerce.give_consent(mara.id, :email, as(&1)),
            &MishkaCommerce.change_credit_by_hand(
              mara.id,
              %{amount: 1, reason: "x", source: :gift},
              as(&1)
            )
          ] do
        world |> assert_unchanged(&act(&1, "reaches over", step)) |> assert_refused()
      end

      for read <- [
            MishkaCommerce.customer_notes!(mara.id, as(world)),
            MishkaCommerce.customer_credit!(mara.id, as(world)),
            MishkaCommerce.customer_history!(mara.id, as(world)),
            Ash.read!(Address, as(world)),
            Ash.read!(Consent, as(world))
          ],
          do: assert(read == [])

      assert Ash.load!(other, [:notes, :credit, :addresses], as(world)).credit == nil
    end
  end

  test "a list of many costs the same few queries, and is found and ordered by what it hides" do
    world =
      Enum.reduce(1..12, shop(), fn n, world ->
        customer(world, :"c#{n}", name: "Buyer #{n}", address: %{city: "Town #{n}"}, credit: n)
      end)

    load = [:city, :country, :credit, :takes_emails, :notes_count, :has_account]
    query = Customer |> Ash.Query.for_read(:list, %{}, as(world)) |> Ash.Query.load(load)

    assert_queries(world, 2, fn world ->
      act(world, "lists", fn _world -> Ash.read(query) end)
    end)

    assert [%{name: "Buyer 1"}, %{name: "Buyer 10"} | _] =
             query |> Ash.Query.sort(:by_name) |> Ash.read!()

    town = query |> Ash.Query.filter(found_by(text: "tOwN 7")) |> Ash.read!()
    assert [%{name: "Buyer 7"}] = town
    assert query |> Ash.Query.filter(found_by(text: "%")) |> Ash.read!() == []
  end

  test "a tag comes off with a row read before the tag was there" do
    world = world() |> store(:kiln) |> person(:owner) |> customer(:mara)
    before = thing(world, :mara)
    MishkaCommerce.tag_customer!(before, "Cafe", as(world))
    assert %{tags: []} = MishkaCommerce.untag_customer!(before, "cafe", as(world))
    assert %{tags: []} = known(world, :mara)
  end
end
