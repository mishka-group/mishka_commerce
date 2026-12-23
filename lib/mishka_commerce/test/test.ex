# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test do
  @moduledoc """
  The test kit of Commerce, for its own suite and for a plugin's: `test_helper.exs` starts it, a test
  makes a store in the sandbox and puts a plugin in.

      # test/test_helper.exs
      MishkaCommerce.Test.setup!(
        otp_app: :my_shop,
        repo: MyShop.Repo,
        endpoint: MyShop.TestEndpoint,
        plugins: MyShop.Application.plugins()
      )

      # a test
      store = MishkaCommerce.Test.store()
      MishkaCommerce.Test.plug_in(store, MyShop.Test.Hooks.NoPoBoxes)
      packer = MishkaCommerce.Test.actor(store, :packer)

  Most tests read better as a pipe over a world of stores, people and things: `MishkaCommerce.Test.Case`,
  with `MishkaCommerce.Test.World` and `MishkaCommerce.Test.Assertions`. This module is what those are
  made of, for a test that needs one part alone. `MishkaCommerce.Test.PluginCase` proves a plugin and
  `MishkaCommerce.Test.TenantCase` a domain.

  ## Side by side

  Nearly every test is `async: true`. Its rows are in its own sandbox and its store is its own, so are
  its settings, its switches and, through them, its plugins: `plug_in/2`, `answer/3` and `hear/2` take
  a store, and no other store notices.

  Three things are the node's, and a test of them is `async: false`: `plug_in/1`, which puts a plugin in
  for every store; a setting saved through `MishkaCommerce.Settings.put/4`, which a process of the node reads
  back; and a page, whose site is served from a cache of the node.

  It needs ExUnit, which a host has in its tests only: nothing here is called from Commerce's own code.
  """

  import ExUnit.Callbacks, only: [on_exit: 1, on_exit: 2]

  require Ash.Query

  alias MishkaCmsCore.Accounts.{Permission, User, UserPermission}
  alias MishkaCmsCore.Runtime.States.SettingsState
  alias MishkaCmsCore.Settings
  alias MishkaCmsCore.Test.{Boot, Factory, Installer}
  alias MishkaCommerce.{Events, Permissions, Plugins, Provision, Topics}
  alias MishkaCommerce.Test.{Desk, StandIn}

  @notices Events.notices()
  @questions Events.questions()

  @typedoc "A store: its site and its profile."
  @type store :: %{site: struct(), profile: struct()}

  @doc """
  Boots a suite around Commerce once, for `test_helper.exs`: `MishkaCmsCore.Test.Boot.start!/1` with
  the core's and Commerce's plugins added to `opts[:plugins]`, and Commerce's permission names to the
  stored catalogue, so a test that grants one only reads it.
  """
  @spec setup!(keyword()) :: :ok
  def setup!(opts) do
    shipped = MishkaCmsCore.Application.plugins() ++ MishkaCommerce.Application.plugins()
    names = MishkaCmsCore.Install.Bootstrap.permissions() ++ Permissions.all()

    opts
    |> Keyword.update(:plugins, shipped, &Enum.uniq(shipped ++ &1))
    |> Keyword.put_new(:permissions, names)
    |> Boot.start!()

    :ok = load_settings!(Keyword.fetch!(opts, :repo))
    :ok = MishkaPay.Test.setup!()
    Desk.open!()
  end

  # The core loads every definition as it boots, and seeds the defaults of its own: here in a transaction that is
  # rolled back, so the suite's database stays empty.
  defp load_settings!(repo) do
    {:error, :loaded} =
      repo.transaction(fn ->
        Settings.load_definitions()
        repo.rollback(:loaded)
      end)

    :ok
  end

  @doc """
  A new store: a site, set up as an install sets it up, without the pages of the shop (`open/2`). `overrides` are the site's
  (`MishkaCmsCore.Test.Factory.create_site!/1`).
  """
  @spec store(keyword()) :: store()
  def store(overrides \\ []), do: overrides |> Factory.create_site!() |> open()

  @doc """
  Makes `site` a store. `shop: true` writes the pages, the blocks and the words of the shop too, as an install does: few tests look
  at them, and they are three quarters of the work.
  """
  @spec open(struct(), keyword()) :: store()
  def open(site, opts \\ []) do
    {:ok, _report} =
      Provision.ensure!(site.id, %{}, actor: account(nil, ["*"]), shop: opts[:shop] == true)

    %{site: site, profile: MishkaCommerce.store_profile!(tenant: site.id, authorize?: false)}
  end

  @doc """
  A person of the store: `:owner`, who holds the whole shop; one of
  `MishkaCommerce.Permissions.roles/0` (`:packer`); `:nobody`, who holds nothing; a list of permission
  names; or `:master`, who is a master of the install.

  The account is written as rows, with no sign-up, since the sign-up is the core's and costs more than
  the store. Who signs in on a page comes from `MishkaCmsCore.Test.Admin`.
  """
  @spec actor(store(), atom() | [String.t()]) :: struct()
  def actor(_store, :master), do: account(nil, ["*"])
  def actor(store, :owner), do: actor(store, ["admin:dashboard:commerce:*"])
  def actor(store, :nobody), do: actor(store, [])

  def actor(store, role) when is_atom(role),
    do: actor(store, Keyword.fetch!(Permissions.roles(), role))

  def actor(%{site: site}, names) when is_list(names), do: account(site.id, names)

  defp account(site_id, names) do
    user = Ash.Seed.seed!(User, %{email: Factory.unique_email("person"), site_id: site_id})
    held = permissions(names)
    Ash.Seed.seed!(UserPermission, Enum.map(held, &%{user_id: user.id, permission_id: &1.id}))
    %{user | permissions: held}
  end

  defp permissions([]), do: []

  defp permissions(names) do
    held =
      Permission |> Ash.Query.filter(name in ^names) |> Ash.read!(authorize?: false, page: false)

    held ++ Enum.map(names -- Enum.map(held, & &1.name), &Factory.named_permission!/1)
  end

  @doc """
  Puts `plugin`, a module made with one of Commerce's contracts, in for `store` alone: it joins its
  event for the rest of the run, off for every store, and is switched on here. So the test is
  `async: true`. One that Commerce ships is on for every store already and stays so.

  With a plugin and no store, or with a mishka_installer hook of another package, which has no switch,
  see `plug_in/1`.
  """
  @spec plug_in(store(), module()) :: :ok
  @spec plug_in(module(), map()) :: :ok
  def plug_in(%{site: _site} = store, plugin) when is_atom(plugin) do
    if Plugins.contract?(plugin) do
      key = Plugins.plugin_key(plugin)
      if plugin not in MishkaCommerce.Application.plugins(), do: join_off(plugin, key)
      switch!(store, key, true)
    else
      raise ArgumentError,
            "#{inspect(plugin)} has no switch of a store: use plug_in/1 in a test that is not async"
    end
  end

  def plug_in(plugin, attrs) when is_atom(plugin) and is_map(attrs) do
    if Plugins.contract?(plugin), do: on_everywhere(plugin, Plugins.plugin_key(plugin))
    Installer.register!(plugin, plugin.config(:__event__), Map.merge(priority(plugin), attrs))
  end

  @doc """
  Puts `plugin`, a plugin of Commerce or any mishka_installer hook, on its event for every store, for
  the length of the test, which is `async: false`. `plug_in(plugin, attrs)` takes the `attrs` of
  `MishkaCmsCore.Test.Installer.register!/3` too.
  """
  @spec plug_in(module()) :: :ok
  def plug_in(plugin) when is_atom(plugin), do: plug_in(plugin, %{})

  defp on_everywhere(plugin, key) do
    :ok = SettingsState.delete(nil, switch_key(key))

    if plugin not in MishkaCommerce.Application.plugins(),
      do: on_exit(fn -> SettingsState.put(nil, switch_key(key), %{"value" => false}) end)
  end

  defp join_off(plugin, key) do
    :ok = SettingsState.put(nil, switch_key(key), %{"value" => false})
    :ok = Desk.join(plugin, plugin.config(:__event__), priority(plugin))
  end

  defp priority(plugin) do
    if Plugins.contract?(plugin),
      do: %{priority: plugin.__contract_values__().priority},
      else: %{}
  end

  @doc """
  A plugin of the store answers the question `event` with `fun`, which is given the payload and
  answers as `c:MishkaCommerce.Plugin.Question.ask/2` does, or fails. It is asked after the others.

      Test.answer(store, Events.order_before_place(), fn _payload -> {:refuse, "Not today."} end)
  """
  @spec answer(store(), String.t(), (map() -> term())) :: :ok
  def answer(store, event, fun) when event in @questions, do: stand_in(store, event, fun)

  @doc "Sends the test `{:heard, event, payload}` each time the store is told the notice `event`."
  @spec hear(store(), String.t()) :: :ok
  def hear(store, event) when event in @notices do
    test = self()

    stand_in(store, event, fn payload ->
      send(test, {:heard, event, payload})
      {:ok, payload}
    end)
  end

  defp stand_in(%{site: %{id: site_id}}, event, fun) do
    :ok = StandIn.put(site_id, event, fun)
    on_exit(fn -> Desk.forget(site_id, event) end)
  end

  @doc """
  Turns the plugin `key` on or off for the store, for the length of the test, as
  `MishkaCommerce.Plugins.switch/4` leaves it, the store's pages told too. The value is put in the
  settings cache every reader reads, and in no row, so the test is `async: true`.
  """
  @spec switch!(store(), String.t(), boolean()) :: :ok
  def switch!(%{site: %{id: site_id}} = store, key, on?) when is_boolean(on?) do
    :ok = cached(store, switch_key(key), on?)
    Topics.tell("plugins", :switched, key, site_id)
  end

  @doc """
  Sets a setting of the store for the length of the test, checked against its definition as
  `MishkaCommerce.Settings.put/4` does. It is put in the cache, as `switch!/3` does.
  """
  @spec put!(store(), String.t(), term()) :: :ok
  def put!(store, "commerce.plugin." <> _own = key, value), do: cached(store, key, value)

  def put!(store, "commerce." <> _own = key, value) do
    with %{} = definition <- MishkaCommerce.Settings.definition(key),
         {:ok, checked} <- Settings.cast(definition, value) do
      cached(store, key, checked)
    else
      nil -> raise ArgumentError, "no area defines the setting #{key}"
      :error -> raise ArgumentError, "#{key} does not take #{inspect(value)}"
    end
  end

  defp cached(%{site: %{id: site_id}}, key, value) do
    on_exit({__MODULE__, site_id, key}, fn -> SettingsState.delete(site_id, key) end)
    SettingsState.put(site_id, key, %{"value" => value})
  end

  defp switch_key(key), do: "commerce.plugin.#{key}.on"

  @doc """
  The store's test account with the payment provider `provider`: `keys` are its credentials, and
  `answer` answers every call Mishka Pay makes for this test (`MishkaPay.Test`), so nothing leaves the
  machine. It needs `config :mishka_pay, req_options: [plug: {Req.Test, MishkaPay.Client}]`.
  """
  @spec stub_pay(store(), String.t(), map(), (Plug.Conn.t() -> Plug.Conn.t())) :: :ok
  def stub_pay(%{site: %{id: site_id}}, provider, keys, answer) do
    :ok = MishkaPay.Test.put_keys(provider, keys, "commerce:#{site_id}:test")
    MishkaPay.Test.stub_http(answer)
  end

  @doc """
  Sends the test `{:telemetry, event, measurements, metadata}` for each of `events` until it ends,
  whichever process runs it, only those of `site_id` when it is given.
  """
  @spec watch_telemetry([:telemetry.event_name()], String.t() | nil) :: :ok
  def watch_telemetry(events, site_id \\ nil) do
    id = make_ref()
    :ok = :telemetry.attach_many(id, events, &__MODULE__.heard/4, {self(), site_id})
    on_exit(fn -> :telemetry.detach(id) end)
  end

  @doc false
  def heard(_event, _measurements, %{site_id: other}, {_test, site_id})
      when site_id not in [nil, other],
      do: :ok

  def heard(event, measurements, metadata, {test, _site_id}) do
    send(test, {:telemetry, event, measurements, metadata})
    :ok
  end

  @doc "Runs `fun` and answers its result with the number of queries this process made in it."
  @spec queries((-> result)) :: {result, non_neg_integer()} when result: term()
  def queries(fun) when is_function(fun, 0) do
    repo = Application.fetch_env!(:mishka_cms_core, :repo)
    counter = :counters.new(1, [])
    id = make_ref()
    event = repo.config()[:telemetry_prefix] ++ [:query]
    :ok = :telemetry.attach(id, event, &__MODULE__.counted/4, {self(), counter})

    result = fun.()
    :telemetry.detach(id)
    {result, :counters.get(counter, 1)}
  end

  @doc """
  Runs `fun` and answers its result with the most rows that one query of this process answered in it: a few, for what the
  database adds up, and never more than a batch, for what is read bit by bit.
  """
  @spec most_rows((-> result)) :: {result, non_neg_integer()} when result: term()
  def most_rows(fun) when is_function(fun, 0) do
    repo = Application.fetch_env!(:mishka_cms_core, :repo)
    most = :atomics.new(1, [])
    id = make_ref()
    event = repo.config()[:telemetry_prefix] ++ [:query]
    :ok = :telemetry.attach(id, event, &__MODULE__.answered/4, {self(), most})

    result = fun.()
    :telemetry.detach(id)
    {result, :atomics.get(most, 1)}
  end

  @doc false
  def answered(_event, _measurements, %{result: {:ok, %{num_rows: rows}}}, {test, most})
      when is_integer(rows) do
    if self() == test and rows > :atomics.get(most, 1), do: :atomics.put(most, 1, rows)
    :ok
  end

  def answered(_event, _measurements, _of_no_rows, _test), do: :ok

  @doc false
  def counted(_event, _measurements, _metadata, {test, counter}) do
    case self() do
      ^test -> :counters.add(counter, 1, 1)
      _another -> :ok
    end
  end

  @doc "Subscribes the test to `areas` of the store's news (`MishkaCommerce.Topics`)."
  @spec listen(store(), String.t() | [String.t()]) :: :ok
  def listen(%{site: %{id: site_id}}, areas), do: Topics.subscribe(areas, site_id)
end
