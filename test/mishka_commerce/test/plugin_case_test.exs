# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.PluginCaseTest do
  defmodule RateCase do
    @moduledoc "The case of the suite's own kind, as an area writes one."

    use ExUnit.CaseTemplate
    @behaviour MishkaCommerce.Test.PluginCase

    using opts do
      quote do
        use MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts])
      end
    end

    @impl MishkaCommerce.Test.PluginCase
    def checks, do: [{"quotes a price", &quotes/1}]

    defp quotes(%{plugin: plugin}) do
      assert {:ok, price} = plugin.quote(%{})
      assert is_integer(price)
    end
  end

  defmodule AskedTest do
    use MishkaCommerce.Test.PluginCase,
      plugin: MishkaCommerce.Test.Hooks.Asked,
      payload: %{quantity: 1},
      async: true
  end

  defmodule HeardTest do
    use MishkaCommerce.Test.PluginCase, plugin: MishkaCommerce.Test.Hooks.Heard, async: true
  end

  defmodule SideCardTest do
    use MishkaCommerce.Test.PluginCase, plugin: MishkaCommerce.Test.Hooks.SideCard, async: true
  end

  defmodule FlatRateTest do
    use RateCase, plugin: MishkaCommerce.Test.Hooks.FlatRate, async: true
  end

  use MishkaCommerce.Test.Case, async: true

  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.{Hooks, PluginCase}

  defp check!(name, opts) do
    PluginCase.check!(name, PluginCase.stores(opts), opts)
  end

  defp failed(fun), do: assert_raise(ExUnit.AssertionError, fun).message

  test "each kind is asked what it must keep" do
    names = fn opts -> opts |> PluginCase.checks() |> Enum.map(&elem(&1, 0)) end

    assert "it answers the question" in names.(plugin: Hooks.Asked, payload: %{})
    refute "it answers the question" in names.(plugin: Hooks.Asked)
    assert "it is drawn at its place, for who may see it" in names.(plugin: Hooks.SideCard)
    assert "quotes a price" in names.(plugin: Hooks.FlatRate, checks: RateCase)
  end

  test "a question that fails, or answers neither, does not pass" do
    answers = fn how -> [plugin: Hooks.Asked, payload: %{do: how}] end
    name = "it answers the question"

    assert check!(name, answers.(:refuse))
    assert_raise RuntimeError, fn -> check!(name, answers.(:raise)) end
    assert failed(fn -> check!(name, answers.({:answer, :yes})) end) =~ "answers neither"
    assert failed(fn -> check!(name, answers.({:answer, {:refuse, " "}})) end) =~ "no sentence"
  end

  defmodule Unmarked do
    use GuardedStruct

    guardedstruct do
      field :url, String.t()
      field :token_pair, list(integer())
    end
  end

  defmodule Nested do
    use GuardedStruct

    guardedstruct do
      sub_field :account, struct() do
        field :password, String.t()
      end
    end
  end

  test "settings that hide a secret, by a name nobody marked or in a nested struct, do not pass" do
    assert PluginCase.settings!(Hooks.FlatRate, MishkaCommerce.Samples.Settings)
    assert failed(fn -> PluginCase.settings!(Hooks.FlatRate, Unmarked) end) =~ "token_pair"
    assert failed(fn -> PluginCase.settings!(Hooks.FlatRate, Nested) end) =~ "not flat"
  end

  test "what is no plugin of Commerce is refused by name" do
    assert_raise ArgumentError, ~r/no switch/, fn -> Test.plug_in(Test.store(), Hooks.Plain) end
    assert_raise ArgumentError, ~r/contract/, fn -> PluginCase.checks(plugin: Hooks.Plain) end
  end
end
