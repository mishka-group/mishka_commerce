# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.BuyerTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers

  alias MishkaCmsCore.Accounts.User
  alias MishkaCmsCore.Test.Factory, as: Core
  alias MishkaCommerce.{Amount, Buyers}
  alias MishkaCommerce.Buyers.{Address, Consent, Customer, StoreCredit}

  defp shop, do: store(world(), :kiln)

  defp mara_known(world) do
    customer(world, :mara,
      phone: "+1 503 555",
      tags: ["VIP"],
      address: %{line1: "14 Clay Street"},
      credit: 1800,
      note: "Shouts"
    )
  end

  describe "a guest and an account" do
    test "a checkout makes a guest once, and learns nothing of who was there" do
      email = Core.unique_email("mara")
      world = shop()
      id = site_id(world)

      assert {:ok, %{user_id: nil, name: "Mara"} = made} =
               Buyers.enter(%{email: " #{String.upcase(email)}", name: "Mara"}, id)

      assert {:ok, again} = Buyers.enter(%{email: email, name: "Not Mara", phone: "1"}, id)
      assert again.id == made.id
      assert %{name: "Mara", phone: nil} = Ash.reload!(made, tenant: id, authorize?: false)
    end

    test "typing somebody's address opens nothing, signed in or not" do
      world = shop() |> mara_known() |> account(:thief, proven: false, email: nil)
      email = thing(world, :mara).email

      {:ok, order_is_for} =
        Buyers.enter(%{email: email, name: "Thief"}, site_id(world), person(world))

      assert order_is_for.id == thing(world, :mara).id
      assert known(world, :mara).user_id == nil

      assert {:error, %{errors: [%Ash.Error.Query.NotFound{}]}} =
               MishkaCommerce.my_profile(as(world))

      assert MishkaCommerce.my_addresses!(as(world)) == []
      assert MishkaCommerce.my_credit!(as(world)) == []
    end

    test "an account claims the guest's row only once the email is proven" do
      world =
        shop()
        |> mara_known()
        |> account(:me, email: :mara, proven: false)
        |> act("opens it", &Buyers.open_account(person(&1), site_id(&1)))

      assert world.last == {:error, :email_not_confirmed}
      assert known(world, :mara).user_id == nil

      # What an old session says of the account counts for nothing.
      lying = %{person(world) | confirmed_at: DateTime.utc_now()}
      assert Buyers.open_account(lying, site_id(world)) == {:error, :email_not_confirmed}

      Ash.Seed.update!(person(world), %{confirmed_at: DateTime.utc_now()})
      world = signs_in(world, :mine)

      assert thing(world, :mine).id == thing(world, :mara).id
      assert [%{line1: "14 Clay Street"}] = MishkaCommerce.my_addresses!(as(world))
      assert [%{amount: refund}] = MishkaCommerce.my_credit!(as(world))
      assert Money.equal?(refund, Money.new(:USD, 18))
    end

    test "an account with no guest's row gets its own, the same one each time" do
      world = shop() |> account(:me) |> signs_in(:mine)
      first = thing(world, :mine)
      assert first.email == to_string(person(world).email)
      assert thing(signs_in(world, :mine), :mine).id == first.id
    end

    test "an account of another store's site opens nothing here" do
      world = shop() |> customer(:mara) |> store(:matcha) |> account(:me, email: :mara)
      stranger = person(world)
      world = store(world, :kiln)

      assert Buyers.open_account(stranger, site_id(world)) == {:error, :no_account}
      assert Buyers.open_account(nil, site_id(world)) == {:error, :no_account}
      assert known(world, :mara).user_id == nil
    end

    test "the customer follows its account to a new proven email, and nobody takes it over" do
      world = shop() |> account(:me) |> signs_in(:mine)
      old = thing(world, :mine).email
      new = Core.unique_email("new")
      User |> Ash.get!(person(world).id, authorize?: false) |> Ash.Seed.update!(%{email: new})

      world = world |> account(:other, email: old) |> signs_in(:theirs)
      assert world.last == {:error, :email_taken}

      world = world |> account(:me) |> signs_in(:mine)
      assert thing(world, :mine).email == new
      world = world |> account(:other) |> signs_in(:theirs)
      assert thing(world, :theirs).id != thing(world, :mine).id
    end
  end

  describe "a buyer's own rows" do
    setup do
      world =
        shop()
        |> mara_known()
        |> customer(:ivo, address: %{line1: "9 Ivo Road"}, credit: 700)
        |> account(:mara_in, email: :mara)
        |> signs_in(:mara)

      %{world: world}
    end

    test "they read what is theirs, and nothing the store says of them", %{world: world} do
      me = MishkaCommerce.my_profile!(as(world))
      assert %{name: "Mara", phone: "+1 503 555"} = me

      for hidden <- Customer.staff_only(),
          do: assert(%Ash.ForbiddenField{} = Map.fetch!(me, hidden))

      assert [%{line1: "14 Clay Street"}] = MishkaCommerce.my_addresses!(as(world))
      assert [line] = MishkaCommerce.my_credit!(as(world))
      assert Amount.plain(line.amount) == "18.00"
      assert Amount.same?(line.balance_after, line.amount)
      assert %Ash.ForbiddenField{} = line.reason
      assert %Ash.ForbiddenField{} = line.actor_id
    end

    test "no list of the staff's opens for them, and no note at all", %{world: world} do
      mara = thing(world, :mara)

      for read <- [
            MishkaCommerce.list_customers!(as(world)),
            MishkaCommerce.customer_notes!(mara.id, as(world)),
            MishkaCommerce.customer_history!(mara.id, as(world)),
            MishkaCommerce.customer_credit!(mara.id, as(world)),
            Ash.read!(Address, as(world))
          ],
          do: assert(read == [])

      assert {:error, %{errors: [%Ash.Error.Query.NotFound{}]}} =
               MishkaCommerce.get_customer(mara.id, as(world))

      for step <- [
            &MishkaCommerce.tag_customer(mara, "VIP2", as(&1)),
            &MishkaCommerce.merge_customer(mara, thing(&1, :ivo).id, as(&1)),
            &MishkaCommerce.change_credit_by_hand(
              mara.id,
              %{amount: Money.new(:USD, 1), reason: "Me", source: :gift},
              as(&1)
            )
          ] do
        world |> assert_unchanged(&act(&1, "tries", step)) |> assert_forbidden()
      end
    end

    test "they cannot ask about what is hidden", %{world: world} do
      for {resource, action, field, value} <- [
            {Customer, :my_profile, :tags, ["VIP"]},
            {Customer, :my_profile, :blocked, false},
            {Customer, :my_profile, :block_reason, "x"},
            {StoreCredit, :my_credit, :reason, "x"},
            {StoreCredit, :my_credit, :source, :gift},
            {StoreCredit, :my_credit, :actor_id, Ash.UUID.generate()},
            {Consent, :my_consents, :actor_id, Ash.UUID.generate()}
          ] do
        query = Ash.Query.for_read(resource, action, %{}, as(world))

        assert {:error, _refused} =
                 query |> Ash.Query.filter_input(%{field => value}) |> Ash.read()

        assert {:error, _refused} = query |> Ash.Query.sort_input([{field, :asc}]) |> Ash.read()
      end
    end

    test "they change what is theirs, and no more", %{world: world} do
      [mine] = MishkaCommerce.my_addresses!(as(world))
      other = Ash.read!(Address, tenant: site_id(world), authorize?: false)
      ivos = Enum.find(other, &(&1.line1 == "9 Ivo Road"))

      world =
        world
        |> act(
          "saves",
          &MishkaCommerce.update_my_profile(thing(&1, :mara), %{phone: "2"}, as(&1))
        )
        |> assert_ok()
        |> act("moves house", &MishkaCommerce.update_my_address(mine, %{line1: "2 New"}, as(&1)))
        |> assert_ok()
        |> act("adds", &MishkaCommerce.add_my_address(%{city: "Salem", country: "us"}, as(&1)))
        |> assert_ok()

      for step <- [
            &MishkaCommerce.update_my_profile(thing(&1, :ivo), %{phone: "3"}, as(&1)),
            &MishkaCommerce.update_my_address(ivos, %{line1: "Mine"}, as(&1)),
            &MishkaCommerce.remove_my_address(ivos, as(&1))
          ] do
        world |> assert_unchanged(&act(&1, "reaches over", step)) |> assert_refused()
      end

      for {field, value} <- [
            customer_id: thing(world, :ivo).id,
            user_id: person(world).id,
            site_id: Ash.UUID.generate()
          ] do
        world
        |> assert_unchanged(
          &act(&1, "sends #{field}", fn world ->
            facts = Map.put(%{city: "X", country: "US"}, field, value)
            MishkaCommerce.add_my_address(facts, as(world))
          end)
        )
        |> assert_refused()
      end

      world
      |> act("lifts a block", fn world ->
        MishkaCommerce.update_my_profile(
          thing(world, :mara),
          %{phone: "2", blocked: false, email: "x@y.com"},
          as(world)
        )
      end)
      |> assert_refused()

      for name <- [:nobody, :visitor] do
        world
        |> person(name)
        |> act("adds", &MishkaCommerce.add_my_address(%{city: "X", country: "US"}, as(&1)))
        |> assert_refused()
      end
    end

    test "one default at a time, and twenty addresses at most", %{world: world} do
      add = fn world, facts ->
        MishkaCommerce.add_my_address(
          Map.merge(%{city: "Salem", country: "US"}, facts),
          as(world)
        )
      end

      world =
        world
        |> act("adds", &add.(&1, %{default_ship: true, default_bill: true}))
        |> act("adds", &add.(&1, %{default_ship: true, city: "Bend"}))

      addresses = MishkaCommerce.my_addresses!(as(world))
      assert [%{city: "Bend"}] = Enum.filter(addresses, & &1.default_ship)
      assert [%{city: "Salem"}] = Enum.filter(addresses, & &1.default_bill)

      world = Enum.reduce(4..20, world, fn _n, world -> act(world, "adds", &add.(&1, %{})) end)
      world |> assert_ok() |> act("one more", &add.(&1, %{})) |> assert_refused("20 at most")
    end
  end

  describe "consent" do
    test "a yes keeps when, where and the words, and a no is one press" do
      words = "Yes, tell me about new glazes by email."

      world =
        shop()
        |> customer(:mara)
        |> account(:me, email: :mara)
        |> signs_in(:mara)
        |> act("says yes", &MishkaCommerce.give_my_consent(:email, words, as(&1)), keep: :yes)

      assert %{agreed: true, source: :account, text_shown: ^words} = yes = thing(world, :yes)
      assert Buyers.agreed?(thing(world, :mara), :email)
      refute Buyers.agreed?(thing(world, :mara), :sms)

      world = act(world, "says no", &MishkaCommerce.withdraw_my_consent(yes, as(&1)), keep: :no)
      at = yes.at

      assert %{agreed: false, at: ^at, text_shown: ^words, withdrawn_source: :account} =
               thing(world, :no)

      refute Buyers.agreed?(thing(world, :mara), :email)

      world
      |> act("says nothing", &MishkaCommerce.give_my_consent(:email, "", as(&1)))
      |> assert_refused()
    end

    test "nobody answers for another" do
      world =
        shop() |> customer(:mara) |> agrees(:mara) |> account(:other) |> signs_in(:other)

      world
      |> assert_unchanged(
        &act(&1, "takes hers back", fn world ->
          MishkaCommerce.withdraw_my_consent(answer_of(world, :mara), as(world))
        end)
      )
      |> assert_refused()

      assert MishkaCommerce.my_consents!(as(world)) == []
    end
  end

  test "a block holds for the email in any letters, for the address and for a merged email" do
    world =
      shop()
      |> person(:owner)
      |> customer(:mara, address: %{line1: "14 Clay Street", postcode: "97201"})
      |> act("blocks", &MishkaCommerce.block_customer(thing(&1, :mara), "Fraud", as(&1)))

    id = site_id(world)
    at = %{line1: " 14  clay STREET", postcode: "97201", country: "US"}
    assert Buyers.blocked?(%{email: String.upcase(thing(world, :mara).email)}, id)
    assert Buyers.blocked?(%{email: "new@example.com", address: at}, id)
    refute Buyers.blocked?(%{email: "new@example.com", address: %{at | postcode: "1"}}, id)
    refute Buyers.blocked?(%{email: "new@example.com"}, id)

    world = store(world, :matcha)
    refute Buyers.blocked?(%{email: thing(world, :mara).email, address: at}, site_id(world))
  end
end
