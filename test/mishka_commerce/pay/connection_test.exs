# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.ConnectionTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Pay

  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.{Keys, Tenant}
  alias MishkaCommerce.Test.Bank
  alias MishkaPay.Credentials

  defp connect(world, attrs), do: MishkaCommerce.connect_provider(attrs, as(world))
  defp now(world), do: MishkaCommerce.pay_connection!("stripe", as(world))
  defp fetch(world, set), do: Credentials.fetch("stripe", Tenant.name(site_id(world), set))

  defp some(set), do: made_up("stripe", set)

  describe "connecting" do
    test "an owner connects a provider in test mode, and one without the permission may not" do
      world()
      |> store(:kiln)
      |> person(:clerk, ["admin:dashboard:commerce:order"])
      |> act("connects", &connect(&1, %{provider: "stripe", test_keys: some(:test)}))
      |> assert_forbidden()
      |> person(:owner)
      |> act("connects", &connect(&1, %{provider: "stripe", test_keys: some(:test)}), keep: :row)
      |> assert_ok()
      |> assert_announced("payments", :changed)
      |> tap(&assert %{mode: :test, state: :on} = thing(&1, :row))
      |> act("connects again", &connect(&1, %{provider: "stripe", test_keys: some(:test)}))
      |> assert_refused()
    end

    test "nothing is connected without the secret key of its mode" do
      world()
      |> store(:kiln)
      |> person(:owner)
      |> act("connects with nothing", &connect(&1, %{provider: "stripe"}))
      |> assert_refused("Save the test secret key first.")
      |> act("goes live at once", fn world ->
        connect(world, %{provider: "stripe", mode: :live, test_keys: some(:test)})
      end)
      |> assert_refused("Save the live secret key first.")
      |> act("connects what nobody installed", &connect(&1, %{provider: "none"}))
      |> assert_refused("This provider is not installed.")
    end

    test "a master connects one for the store it names" do
      world = world() |> store(:kiln) |> person(:master)
      attrs = %{site_id: site_id(world), provider: "stripe", test_keys: some(:test)}

      assert {:ok, %{site_id: id}} =
               Ash.create(MishkaCommerce.Pay.Connection, attrs,
                 action: :master_connect,
                 actor: person(world)
               )

      assert id == site_id(world)

      owner = person(world, :owner)

      assert {:error, _refused} =
               Ash.create(MishkaCommerce.Pay.Connection, attrs,
                 action: :master_connect,
                 actor: person(owner),
                 tenant: site_id(world)
               )
    end
  end

  describe "a set of keys" do
    if Code.ensure_loaded?(Bank) do
      test "a live key is refused among the test keys, and the reverse" do
        world = world() |> store(:kiln) |> connected() |> person(:owner)

        world
        |> act("puts a live key in the test set", fn world ->
          MishkaCommerce.save_provider_keys(now(world), %{test_keys: some(:live)}, as(world))
        end)
        |> assert_refused("This is a live key. Put it with the live keys.")
        |> act("puts a test key in the live set", fn world ->
          wrapped = %{
            "secret_key" => MishkaCommerce.Helpers.Secret.new(some(:test)["secret_key"])
          }

          MishkaCommerce.save_provider_keys(now(world), %{live_keys: wrapped}, as(world))
        end)
        |> assert_refused("This is a test key. Put it with the test keys.")
      end
    end

    test "a key that is no key is refused, and the message does not hold it" do
      world = world() |> store(:kiln) |> connected() |> person(:owner)
      typed = "sk_test_one two"

      assert {:error, error} =
               MishkaCommerce.save_provider_keys(
                 now(world),
                 %{test_keys: %{"secret_key" => typed}},
                 as(world)
               )

      assert Exception.message(error) =~ "one line with no spaces"
      refute Exception.message(error) =~ typed
    end

    test "each set answers for itself, and an empty box keeps what was saved" do
      world = world() |> store(:kiln) |> connected() |> person(:owner)
      new = some(:test)["publishable_key"]

      assert {:ok, _saved} =
               MishkaCommerce.save_provider_keys(
                 now(world),
                 %{test_keys: %{"secret_key" => "", "publishable_key" => new}},
                 as(world)
               )

      assert {:ok, test} = fetch(world, :test)
      assert {:ok, live} = fetch(world, :live)
      assert {test.mode, live.mode} == {:test, :live}
      assert {test.refunds, live.refunds} == {:many, :many}
      assert test.publishable_key == new
      assert test.secret_key == key(world, :test, "secret_key")
      assert live.secret_key == key(world, :live, "secret_key")
      assert live.webhook_secret == key(world, :live, "webhook_secret")
    end

    test "a set that was never saved answers nothing, and never with the other one" do
      world = world() |> store(:kiln) |> connected("stripe", sets: [:test])
      assert {:ok, _keys} = fetch(world, :test)
      assert {:error, %MishkaPay.Errors.MissingCredentials{}} = fetch(world, :live)
    end

    test "a key that cannot be opened any more makes the set unusable" do
      world = world() |> store(:kiln) |> connected()
      row = connection(world)
      broken = Map.put(row.test_keys, "webhook_secret", "not sealed by us")

      MishkaCommerce.Repo.query!(
        "UPDATE mishka_commerce_pay_connections SET test_keys = $1 WHERE id = $2",
        [broken, Ecto.UUID.dump!(row.id)]
      )

      assert {:error, %MishkaPay.Errors.MissingCredentials{}} = fetch(world, :test)
      assert {:ok, _live} = fetch(world, :live)
    end
  end

  describe "whose keys" do
    test "one store's keys never answer for another, and only a name of ours gets any" do
      world = world() |> store(:kiln) |> connected() |> store(:matcha)
      other = site_id(world)
      kiln = world |> store(:kiln) |> site_id()

      assert {:error, _none} = Credentials.fetch("stripe", Tenant.name(other, :test))

      for asked <- [kiln, "shop:#{kiln}:test", "commerce:#{kiln}", nil, "commerce:*:test"] do
        assert {:error, %MishkaPay.Errors.MissingCredentials{}} =
                 Credentials.fetch("stripe", asked)
      end

      assert {:error, _none} = Credentials.fetch("paypal", Tenant.name(kiln, :test))
    end

    if Code.ensure_loaded?(Bank) do
      test "the keys say whose they are by the store's own name, however it was asked" do
        world = world() |> store(:kiln) |> connected()
        own = Tenant.name(site_id(world), :test)
        loud = "commerce:#{String.upcase(site_id(world))}:test"

        assert MishkaCommerce.Pay.Hooks.Credentials.credentials("stripe", loud).tenant == own
        assert {:ok, %{owner: owner}} = Credentials.fetch("stripe", loud)
        assert {:ok, %{owner: ^owner}} = Credentials.fetch("stripe", own)
      end
    end
  end

  describe "changing it" do
    test "live asks for live keys, and test is always there to go back to" do
      world()
      |> store(:kiln)
      |> connected("stripe", sets: [:test])
      |> person(:owner)
      |> act("goes live", &MishkaCommerce.set_provider_mode(now(&1), :live, as(&1)))
      |> assert_refused("Save the live secret key first.")
      |> act("saves the live keys", fn world ->
        MishkaCommerce.save_provider_keys(now(world), %{live_keys: some(:live)}, as(world))
      end)
      |> assert_ok()
      |> act("goes live", &MishkaCommerce.set_provider_mode(now(&1), :live, as(&1)))
      |> assert_ok()
      |> act("goes back", &MishkaCommerce.set_provider_mode(now(&1), :test, as(&1)))
      |> assert_ok()
    end

    test "a provider that is off keeps its keys for what was paid, and comes back with its ways" do
      world = world() |> store(:kiln) |> connected() |> person(:owner)

      assert {:ok, %{state: :off} = off} =
               MishkaCommerce.disconnect_provider(now(world), as(world))

      assert {:ok, _keys} = fetch(world, :test)
      assert MishkaCommerce.Pay.ways(site_id(world)) == []

      assert {:ok, %{state: :on}} = MishkaCommerce.reconnect_provider(off, as(world))
      assert [%{key: "stripe:card"}] = MishkaCommerce.Pay.ways(site_id(world))
    end
  end

  test "a provider with no keys is live by itself, with a text for each of its ways" do
    if :offline_payment in MishkaPay.Ash.Resource.Kinds.kinds() do
      world = world() |> store(:kiln) |> person(:owner)
      connection = MishkaCommerce.connect_provider!(%{provider: "offline"}, as(world))
      assert %{mode: :live, state: :on} = connection
      [first | _others] = Pay.ways(site_id(world))

      row =
        MishkaCommerce.pay_ways!(as(world)) |> Enum.find(&("offline:" <> &1.method == first.key))

      MishkaCommerce.write_buyer_text!(row, "Our own words.", as(world))
      texts = world |> site_id() |> Pay.ways() |> Enum.map(& &1.buyer_text)
      assert Enum.count(texts, &(&1 == "Our own words.")) == 1
    end
  end

  test "a way is put at a place, and the figures of a provider are live money of 30 days" do
    world = world() |> store(:kiln) |> person(:owner) |> connected() |> connected("paypal")
    [card, paypal] = MishkaCommerce.pay_ways!([query: [sort: :position]] ++ as(world))
    MishkaCommerce.move_pay_way!(paypal, 0, as(world))
    assert ["paypal", "stripe"] = world |> site_id() |> Pay.ways() |> Enum.map(& &1.provider)
    MishkaCommerce.move_pay_way!(paypal, 99, as(world))
    assert ["stripe", "paypal"] = world |> site_id() |> Pay.ways() |> Enum.map(& &1.provider)

    now = DateTime.utc_now()

    for {id, more} <- %{
          "pi_1" => %{},
          "pi_2" => %{status: :failed},
          "pi_test" => %{key_set: :test},
          "pi_old" => %{provider_created_at: DateTime.add(now, -31, :day)},
          "pi_wallet" => %{way: "link"},
          "pi_of_another_store" => %{needs: :not_from_shop}
        } do
      row = %{
        site_id: site_id(world),
        provider: "stripe",
        provider_id: id,
        key_set: :live,
        way: "card",
        status: :paid,
        amount: Decimal.new(1),
        currency: "USD",
        provider_created_at: now,
        synced_at: now
      }

      Ash.Seed.seed!(Pay.Payment, Map.merge(row, more), tenant: site_id(world))
    end

    counted = [load: [:gone_through, :failed]] ++ as(world)
    assert %{gone_through: 1, failed: 1} = Ash.load!(card, [:gone_through, :failed], as(world))

    assert [%{gone_through: 2, failed: 1}] =
             MishkaCommerce.pay_connections!(counted) |> Enum.filter(&(&1.provider == "stripe"))
  end

  test "what a person reads at a key is the provider's own, and never empty" do
    for provider <- ["stripe", "paypal", "nobody"], {_name, said} <- Keys.words(provider) do
      assert is_binary(said.label) and said.label != ""
    end
  end
end
