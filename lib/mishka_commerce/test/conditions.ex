# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Conditions do
  @moduledoc """
  What the cases of the plugins' conditions share (`MishkaCommerce.Test.SegmentFieldCase`,
  `MishkaCommerce.Test.CollectionRuleCase`): the condition a test is given, and that it is one a form can draw.
  """

  import ExUnit.Assertions

  alias MishkaCommerce.Conditions

  @kinds [:number, :money, :text, :choice, :none]

  @doc "What a case checks: `fields` is the group's module, `answers` and `no_sql` ask its own table."
  @spec checks(module(), (map() -> term()), (map() -> term())) :: [
          {String.t(), (map() -> term())}
        ]
  def checks(fields, answers, no_sql) do
    [
      {"what it asks is something the form can draw", &drawn!(&1, fields)},
      {"its condition is a question the database answers", answers},
      {"a value written as SQL is a value", no_sql}
    ]
  end

  @doc "The condition of the plugin with the `op` and `value` of the `use` line."
  @spec condition(map()) :: map()
  def condition(%{plugin: plugin} = checked) do
    %{
      "field" => plugin.__contract_values__().key,
      "op" => checked[:op],
      "value" => checked[:value]
    }
  end

  @doc "What the plugin asks is something the form can draw, and the condition fits it. `fields` is the group's module."
  @spec drawn!(map(), module()) :: true
  def drawn!(%{plugin: plugin, store: %{site: %{id: site_id}}} = checked, fields) do
    assert %{kind: kind} = plugin.asks(site_id)
    assert kind in @kinds
    assert Conditions.problem([condition(checked)], fields.all(site_id)) == nil
  end

  @doc "A value written as SQL is a value: `count` answers how many fit a condition."
  @spec value_only!(map(), (map() -> non_neg_integer())) :: term()
  def value_only!(%{plugin: plugin, store: %{site: %{id: site_id}}} = checked, count) do
    if plugin.asks(site_id).kind == :text,
      do: assert(count.(%{condition(checked) | "value" => "' OR 1=1 --"}) == 0)
  end
end
