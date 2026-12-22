# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Kinds.BeginsTest do
  use MishkaCommerce.Test.CollectionRuleCase,
    plugin: MishkaCommerce.Test.Kinds.Begins,
    op: "with",
    value: "Mu",
    async: true

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.World

  alias MishkaCommerce.Test.Kinds.Begins

  defmodule Broken do
    @moduledoc false
    use MishkaCommerce.Plugin.CollectionRule,
      key: "test.broken",
      label: "Broken",
      summary: "Raises whatever it is asked."

    import Ash.Expr

    @impl true
    def asks(_site_id),
      do: %{kind: :none, ops: [{"raises", "raises"}, {"asks nothing there is", "wrong"}]}

    @impl true
    def holds("wrong", _value, _site_id), do: expr(no_such_field == 1)
    def holds(_op, _value, _site_id), do: raise("no")
  end

  @tag :capture_log
  test "it fills a collection, and with nothing once it is off or raises" do
    world =
      world()
      |> store(:kiln)
      |> plug_in(Begins)
      |> plug_in(Broken)
      |> live(:mug)
      |> live(:bowl)
      |> collection(:mugs, rules: [{"test.begins", "with", "Mu"}])
      |> collection(:broken, rules: [{"test.broken", "raises", nil}])
      |> collection(:wrong, rules: [{"test.broken", "wrong", nil}])

    assert contents(world, :mugs) == [:mug]
    assert contents(world, :broken) == []
    assert contents(world, :wrong) == []
    assert world |> switch("test.begins", false) |> contents(:mugs) == []
  end
end
