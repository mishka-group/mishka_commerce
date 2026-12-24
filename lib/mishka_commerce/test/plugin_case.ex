# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.PluginCase do
  @moduledoc """
  The contract every plugin of Commerce keeps, ours and anybody's, as one line:

      defmodule MyShop.NoPoBoxesTest do
        use MishkaCommerce.Test.PluginCase, plugin: MyShop.NoPoBoxes, async: true
      end

  It proves that the plugin declares what its kind asks, in words a page can show; that it defines every
  function of the kind; that it joins its event; and that a store has it on or off by its own switch,
  with no effect on another store.

  Then what the kind itself asks:

    * a question (`MishkaCommerce.Plugin.Question`) with `payload:`, a map or a `{module, function}`
      that is given the store and answers one: the plugin is asked, and lets it go on or refuses with a
      sentence. It must not fail, since a plugin that fails refuses for everybody;
    * a part of a page (`MishkaCommerce.Slot`): it is drawn at its place, for who may see it alone.

  Write the plugin's own tests below the `use` line. They are given `store` and `other`, two stores
  where the plugin is on in the first.

  ## The case of a kind

  A kind adds what its plugins must do with a case of its own, a list of checks that are each given
  `%{plugin: plugin, store: store, other: other}` and the options of the `use` line:

      defmodule MishkaCommerce.Test.RateCase do
        use ExUnit.CaseTemplate
        @behaviour MishkaCommerce.Test.PluginCase

        using opts do
          quote do: use(MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts]))
        end

        @impl MishkaCommerce.Test.PluginCase
        def checks, do: [{"quotes a price", &quotes/1}]

        defp quotes(%{plugin: plugin}), do: assert({:ok, price} = plugin.quote(%{}, %{}))
      end
  """

  use ExUnit.CaseTemplate

  alias MishkaCmsCore.Test.PagePartsCase
  alias MishkaCommerce.{Events, Plugins, Slot, Test}
  alias MishkaCommerce.Helpers.Secret
  alias MishkaCommerce.Plugin.Question

  @typedoc "One check: what it proves, in words, and the function that does."
  @type check :: {String.t(), (map() -> term())}

  @doc "What a kind asks of its plugins, beside what every plugin keeps."
  @callback checks() :: [check()]

  using opts do
    quote bind_quoted: [opts: opts, contract: __MODULE__] do
      @plugin_opts opts
      @plugin_contract contract

      setup tags do
        MishkaCmsCore.DataCase.setup_sandbox(tags)
        @plugin_contract.stores(@plugin_opts)
      end

      for {name, _check} <- MishkaCommerce.Test.PluginCase.checks(opts) do
        test "contract: " <> name, context do
          @plugin_contract.check!(unquote(name), context, @plugin_opts)
        end
      end
    end
  end

  @doc false
  def stores(opts) do
    plugin = Keyword.fetch!(opts, :plugin)
    {store, other} = {Test.store(), Test.store()}
    :ok = Test.plug_in(store, plugin)
    :ok = Test.switch!(other, Plugins.plugin_key(plugin), false)
    %{store: store, other: other}
  end

  @doc false
  def checks(opts) do
    more = for kind <- Keyword.get_values(opts, :checks), check <- kind.checks(), do: check
    own() ++ of_kind(kind(opts), opts) ++ more
  end

  @doc false
  def check!(name, context, opts) do
    {^name, check} = List.keyfind!(checks(opts), name, 0)

    opts
    |> Map.new()
    |> Map.merge(Map.take(context, [:store, :other]))
    |> check.()
  end

  defp kind(opts), do: declared(Keyword.fetch!(opts, :plugin)).__struct__

  defp declared(plugin) do
    if not Plugins.contract?(plugin),
      do: raise(ArgumentError, "#{inspect(plugin)} is not made with a contract of Commerce")

    plugin.__contract_values__()
  end

  defp own do
    [
      {"it says what it is", &worded/1},
      {"it defines every function of its kind", &defined/1},
      {"it runs on its event", &runs/1},
      {"a store's switch is its own", &switched/1},
      {"its settings are a flat guarded struct that says what is secret", &settings/1}
    ]
  end

  defp of_kind(Question, opts) do
    case opts[:payload] do
      nil -> []
      _payload -> [{"it answers the question", &answers/1}]
    end
  end

  defp of_kind(Slot, _opts), do: [{"it is drawn at its place, for who may see it", &drawn/1}]
  defp of_kind(_kind, _opts), do: []

  defp worded(%{plugin: plugin}) do
    for {field, said} <- Map.take(plugin.info(), [:label, :summary]) do
      assert is_binary(said) and String.trim(said) != "", "#{inspect(plugin)} has no #{field}"
    end
  end

  defp defined(%{plugin: plugin}) do
    kind = declared(plugin).__struct__
    asked = kind.behaviour_info(:callbacks) -- kind.behaviour_info(:optional_callbacks)

    missing =
      for {name, arity} <- asked, not function_exported?(plugin, name, arity), do: {name, arity}

    assert missing == [], "#{inspect(plugin)} does not define #{inspect(missing)}"
  end

  defp runs(%{plugin: plugin}) do
    assert plugin in Plugins.running(plugin.config(:__event__)),
           "#{inspect(plugin)} is not on #{plugin.config(:__event__)}"
  end

  defp switched(%{plugin: plugin, store: store, other: other}) do
    key = Plugins.plugin_key(plugin)
    stays? = declared(plugin).always_on == true
    Test.switch!(other, key, false)
    assert Plugins.on?(plugin, store.site.id)
    assert Plugins.on?(plugin, other.site.id) == stays?

    Test.switch!(store, key, false)
    Test.switch!(other, key, true)
    assert Plugins.on?(plugin, store.site.id) == stays?
    assert Plugins.on?(plugin, other.site.id)
  end

  defp settings(%{plugin: plugin}) do
    case declared(plugin).settings do
      nil -> :ok
      module -> settings!(plugin, module)
    end
  end

  @doc false
  # A form draws no nested struct, and a secret in one is refused as it is saved.
  def settings!(plugin, module) do
    assert Code.ensure_loaded?(module) and function_exported?(module, :builder, 1)
    nested = for %{kind: kind, name: name} <- module.__fields__(), kind != :field, do: name
    assert nested == [], "the settings of #{inspect(plugin)} are not flat: #{inspect(nested)}"

    hidden =
      for %{name: name} <- module.__fields__(),
          Secret.sounds?(name),
          to_string(name) not in Secret.names(module),
          not declared_open?(module, name),
          do: name

    assert hidden == [],
           "#{inspect(module)} says neither secrets/0 nor not_secret/0 of #{inspect(hidden)}"
  end

  @doc """
  For a kind that has a `state/1`: in a store that did nothing for it, the plugin says that it is ready, or in a sentence
  why it is not.
  """
  @spec stated!(map()) :: term()
  def stated!(%{plugin: plugin, other: other}) do
    case plugin.state(other.site.id) do
      :on -> :ok
      {:off, sentence} -> assert is_binary(sentence) and String.trim(sentence) != ""
    end
  end

  defp declared_open?(module, name),
    do: function_exported?(module, :not_secret, 0) and name in module.not_secret()

  # Asked itself, not through `PluginRun`, which turns a plugin that fails into a refusal.
  defp answers(%{plugin: plugin, store: %{site: site} = store, payload: payload}) do
    given = payload |> given(store) |> Map.put(:site_id, site.id)

    case plugin.ask(given, site.id) do
      {:ok, answered} ->
        assert is_map(answered) and not is_struct(answered)

      {:refuse, sentence} ->
        assert is_binary(sentence) and String.trim(sentence) != "",
               "#{inspect(plugin)} refuses with no sentence"

      other ->
        flunk(
          "#{inspect(plugin)} answers neither {:ok, payload} nor {:refuse, sentence}: #{inspect(other)}"
        )
    end
  end

  defp given({module, function}, store), do: apply(module, function, [store])
  defp given(payload, _store) when is_map(payload), do: payload

  defp drawn(%{plugin: plugin, store: %{site: site}} = checked) do
    {:ok, %{page: page, kind: kind}} = Events.place(declared(plugin).place)
    context = checked |> Map.get(:context, %{}) |> Map.put(:site_id, site.id)
    part = [plugin: plugin, page: page, kind: kind, context: context, own: checked[:own] || false]

    PagePartsCase.listed!(part)
    PagePartsCase.gated!(part)
  end
end
