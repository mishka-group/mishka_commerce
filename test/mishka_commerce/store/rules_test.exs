# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.RulesTest do
  # Not async: the rules are defined for the whole node, and a saved one is read back by a process of it.
  use MishkaCommerce.DataCase, async: false

  import MishkaCommerce.DataCase, only: [rules!: 0]

  alias MishkaCommerce.{Settings, Test}
  alias MishkaCommerce.Store.Rule

  setup do
    rules!()
    store = Test.store()
    %{store: store, keeper: Test.actor(store, ["admin:dashboard:commerce:settings"])}
  end

  defp rule(store, key), do: nil |> Rule.rows(store.site.id) |> Enum.find(&(&1.id == key))

  defp save(rule, value, actor) do
    rule
    |> Ash.Changeset.for_update(:save, %{value: value}, actor: actor, tenant: actor.site_id)
    |> Ash.update()
  end

  test "a definition with a group of the page is a rule of it, a switch before a number", %{
    store: %{site: site}
  } do
    assert ["orders", "stock", "buyers", "extend"] = Rule.groups()

    assert [
             %{kind: :switch, on: true, label: "Order without an account"},
             %{kind: :number, value: 3, unit: "days", min: 1, max: 14}
           ] =
             "orders"
             |> Rule.rows(site.id)
             |> Enum.filter(&String.starts_with?(&1.id, "commerce.test."))
  end

  test "a number is saved inside its limits, for one store", %{store: store, keeper: keeper} do
    other = Test.store()
    days = rule(store, "commerce.test.unpaid_days")

    for refused <- [0, 15, nil], do: assert({:error, _limits} = save(days, refused, keeper))
    assert {:ok, %{value: 14}} = save(days, 14, keeper)

    assert Settings.get(days.id, store.site.id) == 14
    assert Settings.get(days.id, other.site.id) == 3
  end

  test "a save over somebody else's is refused, and so is a stranger's", %{
    store: store,
    keeper: keeper
  } do
    days = rule(store, "commerce.test.unpaid_days")
    {:ok, 5} = Settings.put(keeper, days.id, 5, store.site.id)

    assert {:error, %{errors: [%Ash.Error.Changes.StaleRecord{}]}} = save(days, 7, keeper)
    now = rule(store, "commerce.test.unpaid_days")
    assert {:error, _forbidden} = save(now, 7, Test.actor(store, :packer))
    assert Settings.get(days.id, store.site.id) == 5
  end
end
