# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.StoreProfileTest do
  use MishkaCommerce.DataCase, async: true

  alias MishkaCommerce.{Amount, Repo}
  alias MishkaCommerce.Store.StoreProfile
  alias MishkaCommerce.Test

  @details %{legal_name: "Kiln and Co. Ltd", address: "14 Clay Street\nPortland"}

  setup do
    store = Test.store()
    %{store: store, keeper: Test.actor(store, ["admin:dashboard:commerce:settings"])}
  end

  defp change(profile, input, actor),
    do: MishkaCommerce.update_store_profile(profile, Map.merge(@details, input), actor: actor)

  test "its keeper changes the details, cleaned", %{store: store, keeper: keeper} do
    assert {:ok, changed} =
             change(
               store.profile,
               %{
                 legal_name: "  Kiln   and Co. Ltd ",
                 time_zone: "Europe/Berlin",
                 weight_unit: "imperial"
               },
               keeper
             )

    assert changed.legal_name == "Kiln and Co. Ltd"
    assert {changed.time_zone, changed.weight_unit} == {"Europe/Berlin", :imperial}
  end

  test "the printed name and address are asked for, and a time zone must be one", %{
    store: store,
    keeper: keeper
  } do
    for input <- [
          %{legal_name: " "},
          %{address: nil},
          %{legal_name: String.duplicate("a", 81)},
          %{time_zone: "Mars/Base"}
        ],
        do: assert({:error, %Ash.Error.Invalid{}} = change(store.profile, input, keeper))
  end

  test "nobody else of the store changes them, and no number or state is taken", %{
    store: store,
    keeper: keeper
  } do
    assert {:error, %Ash.Error.Forbidden{}} =
             change(store.profile, %{}, Test.actor(store, :packer))

    for input <- [
          %{last_order_number: 1},
          %{state: :open},
          %{currency: "EUR"},
          %{order_prefix: "AB"}
        ],
        do: assert({:error, %Ash.Error.Invalid{}} = change(store.profile, input, keeper))
  end

  test "a master changes any store's", %{store: %{profile: %{id: id}} = store} do
    master = Test.actor(store, :master)

    assert {:ok, %{legal_name: "Kiln and Co. Ltd"}} =
             StoreProfile
             |> Ash.get!(id, action: :master_get, actor: master)
             |> Ash.Changeset.for_update(:master_update, @details, actor: master)
             |> Ash.update()
  end

  test "a visitor reads what the shop counts in, and nothing of who it is", %{
    store: %{site: site} = store
  } do
    assert {:ok, profile} = MishkaCommerce.public_store_profile(tenant: site.id)
    assert {profile.currency, profile.state} == {"USD", :setting_up}
    assert %Ash.NotLoaded{} = profile.legal_name
    assert %Ash.NotLoaded{} = profile.goal

    assert {:error, _forbidden} =
             MishkaCommerce.store_profile(tenant: site.id, actor: Test.actor(store, :nobody))
  end

  test "a store is set up once, by nobody but the system", %{store: %{profile: profile} = store} do
    facts = Map.merge(@details, %{currency: "JPY", order_prefix: "TEA", time_zone: "Asia/Tokyo"})

    for role <- [:owner, :master] do
      assert {:error, %Ash.Error.Forbidden{}} =
               MishkaCommerce.set_up_store(profile, facts, actor: Test.actor(store, role))
    end

    assert {:ok, %{state: :open, currency: "JPY"} = open} =
             MishkaCommerce.set_up_store(profile, facts, authorize?: false)

    assert {:error, %Ash.Error.Invalid{}} =
             MishkaCommerce.set_up_store(open, %{facts | currency: "USD"}, authorize?: false)
  end

  test "what it wants to sell in a month is in its own currency, for the action and for the table",
       %{
         store: %{profile: profile}
       } do
    facts = Map.merge(@details, %{currency: "JPY", order_prefix: "TEA", time_zone: "Asia/Tokyo"})
    set_up = &MishkaCommerce.set_up_store(profile, Map.put(facts, :goal, &1), authorize?: false)

    for wrong <- [
          Amount.of("USD", 34_000),
          Amount.of("JPY", -1),
          Amount.of("JPY", Amount.most() + 1)
        ],
        do: assert({:error, %Ash.Error.Invalid{}} = set_up.(wrong))

    assert {:ok, %{id: id, goal: goal}} = set_up.(Amount.of("JPY", 3_400_000))
    assert Amount.same?(goal, Amount.of("JPY", 3_400_000))

    assert {:error, %{postgres: %{constraint: "store_profile_goal"}}} =
             Repo.query(
               "UPDATE mishka_commerce_store_profiles SET goal = '(USD,34000)' WHERE id = $1",
               [Ecto.UUID.dump!(id)],
               mode: :savepoint
             )
  end

  test "a site is one store", %{store: %{site: site}} do
    assert {:error, %Ash.Error.Invalid{}} =
             StoreProfile
             |> Ash.Changeset.for_create(:install, %{order_prefix: "TWO"},
               tenant: site.id,
               authorize?: false
             )
             |> Ash.create()
  end
end
