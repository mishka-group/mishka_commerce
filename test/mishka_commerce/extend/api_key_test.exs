# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.ApiKeyTest do
  use MishkaCommerce.Test.Case, async: true

  require Ash.Query

  alias MishkaCmsCore.Accounts.UserPermission
  alias MishkaCommerce.Extend.{ApiKey, Keys, Rights}
  alias MishkaCommerce.Permissions

  defp made(world, facts \\ %{}) do
    facts = Map.merge(%{name: "Stock sync", rights: ["orders:read"], days: 90}, facts)
    act(world, "makes a key", &MishkaCommerce.make_api_key(facts, as(&1)), keep: :key)
  end

  defp token(world), do: thing(world, :key).__metadata__.plaintext_api_key

  @keeper Permissions.names(:developer) ++ Permissions.names(:order)

  defp shop(names \\ @keeper), do: world() |> store(:plain) |> person(:keeper, names)

  test "a key is shown once: the row has only its fingerprint and its last four letters" do
    world = made(shop())
    token = token(world)
    assert token =~ ~r/\Amcom_[A-Za-z0-9]{40,}_[A-Za-z0-9]+\z/

    row = MishkaCommerce.api_key!(thing(world, :key).id, as(world))
    assert row.last4 == String.slice(token, -4, 4)
    assert row.made_by_id == person(world).id
    refute Map.has_key?(row.__metadata__, :plaintext_api_key)
    refute inspect(Map.from_struct(row), limit: :infinity) =~ token
    refute inspect(row, limit: :infinity) =~ Base.encode16(row.key_hash)
    assert Keys.mask(row) == "mcom_••••••••" <> row.last4
  end

  test "the history of the store says that it was made and revoked, and never has the key" do
    world = made(shop())
    MishkaCommerce.revoke_api_key!(thing(world, :key), as(world))

    told = Ash.read!(MishkaCommerce.EventLog, tenant: site_id(world), authorize?: false)
    actions = for %{resource: ApiKey, action: action} <- told, do: action
    assert Enum.sort(actions) == [:create, :revoke]
    refute inspect(told, limit: :infinity, printable_limit: :infinity) =~ token(world)
    assert_in_words(ApiKey)
  end

  test "it opens its own store until it is revoked or its day comes" do
    world = made(shop())
    token = token(world)
    site_id = site_id(world)
    assert {:ok, %{site_id: ^site_id, last_used_at: %DateTime{}} = key} = Keys.open(token)
    assert Keys.may?(key, "orders:read")
    refute Keys.may?(key, "orders:write")

    MishkaCommerce.revoke_api_key!(thing(world, :key), as(world))
    assert Keys.open(token) == :error

    over = made(world, %{name: "Old"})
    yesterday = DateTime.add(DateTime.utc_now(), -1, :day)
    Ash.Seed.update!(thing(over, :key), %{ends_at: yesterday}, tenant: site_id)
    assert Keys.open(token(over)) == :error
  end

  test "what is no key of ours opens nothing, whatever it looks like" do
    token = token(made(shop()))
    [prefix, secret, crc] = String.split(token, "_")

    for wrong <- [
          nil,
          "",
          "mcom",
          "mcom_a_b",
          "other_#{secret}_#{crc}",
          "#{prefix}_#{String.reverse(secret)}_#{crc}",
          token <> "a",
          String.duplicate(token, 50)
        ],
        do: assert(Keys.open(wrong) == :error)
  end

  test "a key without a right, with a right nobody has, or with a name taken is refused, in words" do
    world = made(shop())
    assert_refused(made(world, %{name: "Till", rights: []}), "Pick at least one thing it may do.")
    assert_refused(made(world, %{name: "Till", rights: ["orders:all"]}))
    assert_refused(made(world, %{name: "Till", rights: ["orders:read all"]}))
    assert_refused(made(world), "There is a key with this name already.")
    assert_refused(made(world, %{name: "  "}), "is required")

    MishkaCommerce.revoke_api_key!(thing(world, :key), as(world))
    assert_ok(made(world))
  end

  test "a key ends when it was told to, and one without days does not" do
    world = made(shop(), %{days: 30})
    assert_in_delta DateTime.diff(thing(world, :key).ends_at, DateTime.utc_now(), :hour), 720, 1
    assert %{ends_at: nil} = thing(made(world, %{name: "Forever", days: nil}), :key)
  end

  test "who may not, and another store, see and make none" do
    world = made(shop())
    packer = person(world, :packer)
    assert_forbidden(made(packer, %{name: "Mine"}))
    assert MishkaCommerce.api_keys!(as(packer)) == []

    other = world |> store(:other) |> person(:owner)
    assert MishkaCommerce.api_keys!(as(other)) == []
    assert {:error, _gone} = MishkaCommerce.api_key(thing(world, :key).id, as(other))
    assert {:error, _no} = MishkaCommerce.revoke_api_key(thing(world, :key), actor: person(other))
  end

  test "nobody gives a key more than they hold, and it is said which right is too much" do
    world = shop()
    refused = made(world, %{rights: ["orders:read", "orders:write", "payouts:read"]})

    assert_refused(
      refused,
      "You cannot give what you do not hold yourself: Change orders, Read payouts."
    )

    assert MishkaCommerce.api_keys!(as(world)) == []

    assert_ok(made(shop(["admin:dashboard:commerce:*"]), %{rights: Rights.all()}))
    names = Permissions.names(:developer) ++ ["admin:dashboard:commerce:order_move"]
    assert_refused(made(shop(names), %{rights: ["orders:write"]}))
  end

  test "a master makes a key for any store, and an account of another store has nothing to give" do
    world = shop()
    site_id = site_id(world)
    master = person(person(world, :master))
    assert Rights.held(master, site_id) == Rights.all()
    other = person(shop(["admin:dashboard:commerce:*"]))
    assert Rights.held(other, site_id) == []
    assert Rights.held(nil, site_id) == []
  end

  test "a right that is taken from who made it is gone from the key that moment, and it says so" do
    world = made(shop(), %{rights: ["orders:read", "webhooks:write"]})
    maker = person(world)
    assert {:ok, %{rights: ["orders:read", "webhooks:write"]}} = Keys.open(token(world))

    take(maker, :order)
    assert {:ok, %{rights: ["webhooks:write"]} = key} = Keys.open(token(world))
    refute Keys.may?(key, "orders:read")
    row = MishkaCommerce.api_key!(key.id, [load: [:lost]] ++ as(world))
    assert %{rights: ["orders:read", "webhooks:write"], lost: ["orders:read"]} = row

    Ash.Seed.update!(thing(world, :key), %{made_by_id: Ash.UUID.generate()},
      tenant: site_id(world)
    )

    assert {:ok, %{rights: []}} = Keys.open(token(world))
  end

  defp take(person, area) do
    names = Permissions.names(area)
    ids = for %{name: name, id: id} <- person.permissions, name in names, do: id

    UserPermission
    |> Ash.Query.filter(user_id == ^person.id and permission_id in ^ids)
    |> Ash.bulk_destroy!(:destroy, %{}, authorize?: false, strategy: [:atomic, :stream])
  end

  test "every right has words" do
    for right <- Rights.all(), do: assert(Rights.label(right) != "")
  end
end
