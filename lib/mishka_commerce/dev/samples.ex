# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Dev.Samples do
  @moduledoc """
  The sample world: the three stores of the design, opened on the core's three development sites, so
  a page can be compared with its board number for number.

  | Store | Site | Currency | Languages |
  |---|---|---|---|
  | `kiln`, a ceramics studio | `localhost` | US dollar | English, Spanish |
  | `matcha`, a tea shop | `site-a` | yen, the tax in its prices | Japanese, English |
  | `dar`, a coffee roaster | `site-b` | dirham | Arabic (right to left), English |

  ## The data

  Each store is a folder of plain JSON in `lib/mishka_commerce/dev/data/`, one file a topic:
  `store`, `team`, `products`, `collections`, `stock`, `customers`, `delivery`, `offers`, `orders`,
  `returns`, `carts`, `currencies`, `flow`, `fields`, `rules`. `rows/2` reads one. Money is in the currency's
  smallest unit, and a moment is written as how long ago it was (`placed_minutes_ago`,
  `since_days`), which `ago/3` turns into a time, so the world is as fresh as its last seed.

  The files are written from the design by
  `develop/mishka_commerce_design/kit2/export-samples.mjs`, never by hand. They are read when the
  seed runs, so a build carries none of them.

  ## An area's samples

  An area lists its modules in `c:MishkaCommerce.Area.samples/0`, and each has a `run/1` that is given
  the opened store (`MishkaCommerce.Dev.Sample`):

      defmodule MishkaCommerce.Buyers.Samples do
        alias MishkaCommerce.Buyers.Customer
        alias MishkaCommerce.Dev.Samples

        def run(sample) do
          Samples.fill(sample, "customers", Customer, {"email", :email}, fn row ->
            MishkaCommerce.create_customer!(Map.take(row, ["name", "email", "tags"]),
              tenant: sample.site_id,
              actor: sample.actor
            )
          end)
        end
      end

  `fill/5` makes only the rows the store has not, so a second run makes nothing twice and leaves what
  an admin changed as it is. What has no
  name of its own (an order's lines) is made with the row it hangs on.

  Only development runs this: `MishkaCommerce.Hooks.Seed` refuses it in a production build.
  """

  alias MishkaCmsCore.Accounts.User
  alias MishkaCmsCore.Dev
  alias MishkaCmsCore.Runtime.{Languages, Site}
  alias MishkaCmsCore.Settings
  alias MishkaCommerce.Dev.{Sample, SampleStore}
  alias MishkaCommerce.Pay.Keys
  alias MishkaCommerce.Permissions
  alias MishkaCommerce.Store.StoreProfile

  @data Path.join(__DIR__, "data")
  @stores ["kiln", "matcha", "dar"]
  @owner "admin:dashboard:commerce:*"

  @typedoc "What `fill/5` did."
  @type filled :: %{made: non_neg_integer(), kept: non_neg_integer()}

  @doc "The sample stores, in the order of the design."
  @spec stores() :: [SampleStore.t()]
  def stores, do: Enum.map(@stores, &store/1)

  @doc "The sample store `key`, a text: kiln, matcha or dar."
  @spec store(String.t()) :: SampleStore.t()
  def store(key) when key in @stores do
    {:ok, store} = key |> rows("store") |> SampleStore.builder()
    store
  end

  @doc "The topics each store has a file of."
  @spec topics() :: [String.t()]
  def topics do
    @data
    |> Path.join("kiln/*.json")
    |> Path.wildcard()
    |> Enum.map(&Path.basename(&1, ".json"))
  end

  @doc """
  The sample data of one topic, with text keys, for an opened store or a store's key.

      Samples.rows("kiln", "products")
      #=> [%{"key" => "mug", "status" => "live", ...}, ...]

  An order paid by hand is one paid by card while mishka_pay has no such provider. A file with several lists names the one after a dot: `"offers.discounts"`.
  """
  @spec rows(Sample.t() | String.t(), String.t()) :: [map()] | map()
  def rows(%Sample{store: %{key: key}}, topic), do: rows(key, topic)

  # sobelow_skip ["Traversal.FileModule"]
  def rows(key, topic) when key in @stores do
    [file | parts] = String.split(topic, ".")
    whole = [@data, key, file <> ".json"] |> Path.join() |> File.read!() |> Jason.decode!()
    rows = Enum.reduce(parts, whole, &Map.fetch!(&2, &1))

    if topic == "orders" and not Keys.by_hand?("offline"),
      do: Enum.map(rows, &by_card/1),
      else: rows
  end

  defp by_card(%{"payment" => "cod", "total_minor" => whole} = row),
    do: %{row | "method" => "card", "payment" => "paid", "paid_minor" => whole}

  defp by_card(%{"method" => method} = row) when method in ["bank", "cod"],
    do: %{row | "method" => "card"}

  defp by_card(row), do: row

  @doc "The moment `amount` of `unit` before the seed's now."
  @spec ago(Sample.t(), integer(), :minute | :hour | :day) :: DateTime.t()
  def ago(%Sample{now: now}, amount, unit), do: DateTime.add(now, -amount, unit)

  @doc """
  Opens the sample store that belongs on the site: its team, its languages and its details. `:none`
  for a site that has none, which is every site but the three, and an error for a site that is no
  store yet (the seed's part `pages` makes it one).

  The details and the languages are given once, while the store is still being set up. After that they
  are its admin's.
  """
  @spec open(String.t(), (String.t() -> term())) ::
          {:ok, Sample.t()} | :none | {:error, :not_a_store}
  def open(site_id, progress \\ fn _line -> :ok end) do
    site = Ash.get!(Site, site_id, action: :master_get, authorize?: false)

    case Enum.find(stores(), &(&1.site == site.name)) do
      nil -> :none
      store -> open(store, site_id, progress)
    end
  end

  defp open(store, site_id, progress) do
    case Ash.read_one!(StoreProfile, tenant: site_id, authorize?: false) do
      nil -> {:error, :not_a_store}
      profile -> {:ok, opened(profile, store, progress)}
    end
  end

  defp opened(%{site_id: site_id} = profile, store, progress) do
    people = people(store, site_id)
    set_up(profile, store)

    %Sample{
      site_id: site_id,
      store: store,
      people: people,
      actor: Map.fetch!(people, owner(store)),
      now: DateTime.utc_now(),
      progress: progress
    }
  end

  defp owner(store) do
    %{"key" => key} = Enum.find(rows(store.key, "team"), &(&1["role"] == "owner"))
    key
  end

  # The first of a role signs in at `packer@<site>.test`, the second at `packer2@<site>.test`.
  defp people(store, site_id) do
    team = rows(store.key, "team")
    {accounts, _count} = Enum.map_reduce(team, %{}, &account/2)
    users = Dev.Seeds.seed_role_accounts(site_id, accounts)

    team
    |> Enum.zip_with(users, fn %{"key" => key, "name" => name}, user ->
      person = user |> named(name, site_id) |> Ash.load!(:permissions, authorize?: false)
      {key, person}
    end)
    |> Map.new()
  end

  defp account(%{"role" => role}, count) do
    counted = Map.update(count, role, 1, &(&1 + 1))
    {{address(role, counted[role]), names(role)}, counted}
  end

  defp address(role, 1), do: role
  defp address(role, number), do: "#{role}#{number}"

  defp names("owner"), do: [@owner]

  defp names(role),
    do: Keyword.fetch!(Permissions.roles(), String.to_existing_atom(role))

  defp named(%User{name: name} = user, new_name, site_id) when name in [nil, ""],
    do:
      user
      |> Ash.Changeset.for_update(:update, %{name: new_name}, tenant: site_id, authorize?: false)
      |> Ash.update!()

  defp named(user, _new_name, _site_id), do: user

  defp set_up(%{state: :setting_up} = profile, store) do
    speak(store.languages, profile.site_id)
    name(store.name, profile.site_id)
    MishkaCommerce.set_up_store!(profile, SampleStore.facts(store), authorize?: false)
  end

  defp set_up(profile, _store), do: profile

  defp name(name, site_id),
    do: {:ok, _title} = Settings.put("site.title", name, site_id: site_id, category: "general")

  # The site keeps the languages it had, after the store's: its pages are written in them.
  defp speak(languages, site_id) do
    {:ok, _languages} =
      Settings.put("site.languages", Enum.uniq(languages ++ Languages.site(site_id)),
        site_id: site_id,
        category: "general"
      )
  end

  @doc """
  Makes the rows of `topic` the store has not yet. `{key, attribute}` says how one is known again: the
  data's `key` is what the `attribute` of `resource` holds. `make` is given each missing row and makes
  it, through the resource's own action. `ready?` leaves out the rows that wait for a part of Commerce to come.
  """
  @spec fill(
          Sample.t(),
          String.t(),
          Ash.Resource.t(),
          {String.t(), atom()},
          (map() -> term()),
          (map() -> boolean())
        ) :: filled()
  def fill(%Sample{} = sample, topic, resource, {key, attribute}, make, ready? \\ &is_map/1) do
    held = held(resource, attribute, sample.site_id)
    rows = sample |> rows(topic) |> Enum.filter(ready?)
    {kept, missing} = Enum.split_with(rows, &(to_string(&1[key]) in held))
    Enum.each(missing, make)

    filled = %{made: length(missing), kept: length(kept)}

    sample.progress.(
      "  -> #{sample.store.name}: #{topic}, #{filled.made} made, #{filled.kept} kept"
    )

    filled
  end

  defp held(resource, attribute, site_id) do
    resource
    |> Ash.Query.select([attribute])
    |> Ash.read!(tenant: site_id, authorize?: false, page: false)
    |> MapSet.new(&(&1 |> Map.fetch!(attribute) |> to_string()))
  end
end
