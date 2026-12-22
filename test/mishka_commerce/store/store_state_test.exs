# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.StoreStateTest do
  use MishkaCommerce.Test.Case, async: true

  alias MishkaCmsCore.Layouts.SidebarStatus
  alias MishkaCommerce.{Events, Test}
  alias MishkaCommerce.Store.Helpers.Rates
  alias MishkaCommerce.Store.StoreProfile
  alias MishkaCommerce.Store.Validations.NoAmounts

  @keeper ["admin:dashboard:commerce:settings"]

  defp opened, do: world() |> store(:kiln) |> person(:keeper, @keeper)

  defp pause(world), do: MishkaCommerce.pause_store(profile(world), as(world))
  defp open(world), do: MishkaCommerce.open_store(profile(world), as(world))

  test "a paused store sells nothing until it is opened, and plugins and pages are told" do
    opened()
    |> hear(Events.store_paused())
    |> hear(Events.store_opened())
    |> listen()
    |> act("pauses the store", &pause/1)
    |> assert_ok()
    |> assert_told(Events.store_paused(), &(&1.store.state == :paused))
    |> assert_announced("store", :changed)
    |> act("pauses it again", &pause/1)
    |> assert_refused("The store is not open.")
    |> act("opens it", &open/1)
    |> assert_ok()
    |> assert_told(Events.store_opened(), &(&1.store.state == :open))
  end

  test "the sidebar's note follows at once, and every open page is told" do
    world = opened()
    %{id: site_id} = store(world).site
    Phoenix.PubSub.subscribe(MishkaCmsCore.PubSub, "sidebar:status")
    context = %{current_user: person(world)}
    noted? = fn -> Enum.any?(SidebarStatus.collect(context), &(&1.id == "commerce-paused")) end

    refute noted?.()
    act(world, "pauses the store", &pause/1)
    assert_received {:sidebar_status_changed, ^site_id}
    assert noted?.()
    act(world, "opens it", &open/1)
    assert_received {:sidebar_status_changed, ^site_id}
    refute noted?.()
  end

  test "a plugin may refuse the pause, and one that fails refuses it" do
    world =
      opened()
      |> hear(Events.store_paused())
      |> answer(Events.store_before_pause(), fn _payload -> {:refuse, "A sale is on."} end)
      |> act("pauses the store", &pause/1)
      |> assert_refused("A sale is on.")
      |> refute_told(Events.store_paused())

    assert profile(world).state == :open

    world
    |> answer(Events.store_before_pause(), fn _payload -> raise "a bug" end)
    |> act("pauses the store", &pause/1)
    |> assert_refused()
    |> refute_told(Events.store_paused())
  end

  test "a store without a legal name does not open, and only its keeper opens it" do
    %{profile: new} = store = Test.store()
    as = [actor: Test.actor(store, @keeper), tenant: store.site.id]

    assert {:error, refused} = MishkaCommerce.open_store(new, as)
    assert Exception.message(refused) =~ "needs its legal name and its address first"

    details = %{legal_name: "Kiln Ltd", address: "1 Clay St"}
    named = MishkaCommerce.update_store_profile!(new, details, as)
    assert {:ok, %{state: :open}} = MishkaCommerce.open_store(named, as)

    opened() |> person(:packer) |> act("pauses the store", &pause/1) |> assert_forbidden()
  end

  test "the prefix is of the next orders, and the older version loses" do
    world = opened()
    old = profile(world)

    world
    |> act("sets the prefix", &MishkaCommerce.renumber_store(old, %{order_prefix: "zz9"}, as(&1)))
    |> assert_ok()
    |> act("sets it from an old page", fn world ->
      MishkaCommerce.renumber_store(old, %{order_prefix: "AB"}, as(world))
    end)
    |> assert_refused()
    |> act("types too much", fn world ->
      MishkaCommerce.renumber_store(profile(world), %{order_prefix: "TOOLONG"}, as(world))
    end)
    |> assert_refused()

    assert profile(world).order_prefix == "ZZ9"
  end

  describe "the currency" do
    test "changes while the store holds no amount, and the goal goes with it" do
      world = opened() |> person(:owner)
      MishkaCommerce.show_currency!(%{code: "EUR", rate: "0.9"}, as(world))

      assert {:ok, %{currency: "GBP", goal_minor: nil}} =
               MishkaCommerce.change_store_currency(
                 profile(world),
                 %{currency: "GBP"},
                 as(world)
               )

      rates = Rates.of(site_id(world))
      assert {rates.base, rates.rates} == {"GBP", %{}}
    end

    test "is fixed once the store holds an amount, and its page can ask" do
      world = opened()
      id = site_id(world)
      refute NoAmounts.any?(id)
      assert NoAmounts.any?(id, [StoreProfile])

      assert {:error, %{field: :currency, message: "The store has prices or orders" <> _}} =
               NoAmounts.validate(%{data: profile(world)}, [resources: [StoreProfile]], %{})

      MishkaCommerce.change_store_currency!(profile(world), %{currency: "GBP"}, as(world))
      refute NoAmounts.any?(id, [StoreProfile])
    end

    test "is one we know" do
      opened()
      |> act("charges in nonsense", fn world ->
        MishkaCommerce.change_store_currency(profile(world), %{currency: "QQQ"}, as(world))
      end)
      |> assert_refused("This is no currency we know.")
    end
  end
end
