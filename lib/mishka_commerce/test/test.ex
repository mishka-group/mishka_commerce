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
      %{site: site} = store = MishkaCommerce.Test.store()
      MishkaCommerce.Test.plug_in(MyShop.Test.Hooks.NoPoBoxes)
      packer = MishkaCommerce.Test.actor(store, :packer)

  It needs ExUnit, which a host has in its tests only: nothing here is called from Commerce's own code.
  A plugin joins an event of the whole node, so a test that calls `plug_in/1` is `async: false`.
  """

  import ExUnit.Callbacks, only: [on_exit: 1]

  alias MishkaCmsCore.Runtime.States.SettingsState
  alias MishkaCmsCore.Test.{Boot, Factory, Installer}
  alias MishkaCommerce.{Permissions, Provision, Settings, Topics}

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
  end

  @doc """
  A new store: a site, set up as an install sets it up. `overrides` are the site's
  (`MishkaCmsCore.Test.Factory.create_site!/1`).
  """
  @spec store(keyword()) :: store()
  def store(overrides \\ []), do: overrides |> Factory.create_site!() |> open()

  @doc "Makes `site` a store."
  @spec open(struct()) :: store()
  def open(site) do
    {:ok, _report} =
      Provision.ensure!(site.id, %{}, actor: Factory.create_user_with_permissions!(["*"]))

    %{site: site, profile: MishkaCommerce.store_profile!(tenant: site.id, authorize?: false)}
  end

  @doc """
  A person of the store: one of `MishkaCommerce.Permissions.roles/0` (`:packer`), `:nobody` who holds
  nothing, a list of permission names, or `:master`, who is a master of the install.
  """
  @spec actor(store(), atom() | [String.t()]) :: struct()
  def actor(_store, :master), do: Factory.create_user_with_permissions!(["*"])
  def actor(store, :nobody), do: actor(store, [])

  def actor(store, role) when is_atom(role),
    do: actor(store, Keyword.fetch!(Permissions.roles(), role))

  def actor(%{site: site}, names) when is_list(names),
    do: Factory.create_user_with_permissions!(names, site_id: site.id)

  @doc """
  Puts `plugin`, a module made with one of Commerce's contracts or any mishka_installer hook, on its
  event for the length of the test. `attrs` are `MishkaCmsCore.Test.Installer.register!/3`'s.
  """
  @spec plug_in(module(), map()) :: :ok
  def plug_in(plugin, attrs \\ %{}),
    do: Installer.register!(plugin, plugin.config(:__event__), Map.merge(priority(plugin), attrs))

  defp priority(plugin) do
    case MishkaCommerce.Plugins.contract?(plugin) do
      true -> %{priority: plugin.__contract_values__().priority}
      false -> %{}
    end
  end

  @doc "Turns the plugin `key` on or off for the store, for the length of the test."
  @spec switch!(store(), String.t(), boolean()) :: :ok
  def switch!(%{site: %{id: site_id}} = store, key, on?) do
    {:ok, ^on?} = MishkaCommerce.Plugins.switch(actor(store, :master), key, on?, site_id)
    forget(store, "commerce.plugin.#{key}.on")
  end

  @doc "Sets a setting of the store for the length of the test."
  @spec put!(store(), String.t(), term()) :: :ok
  def put!(%{site: %{id: site_id}} = store, key, value) do
    {:ok, _value} = Settings.put(actor(store, :master), key, value, site_id)
    forget(store, key)
  end

  # A setting is read from a cache of the node, which the sandbox does not roll back.
  defp forget(%{site: %{id: site_id}}, key),
    do: on_exit(fn -> SettingsState.delete(site_id, key) end)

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
