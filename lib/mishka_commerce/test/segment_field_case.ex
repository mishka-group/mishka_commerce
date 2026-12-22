# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.SegmentFieldCase do
  @moduledoc """
  What every field of a segment keeps (`MishkaCommerce.Plugin.SegmentField`), ours and anybody's, as one line:

      defmodule MyShop.PointsFieldTest do
        use MishkaCommerce.Test.SegmentFieldCase,
          plugin: MyShop.PointsField,
          op: "over",
          value: 100,
          async: true
      end

  On top of what every plugin of Commerce keeps (`MishkaCommerce.Test.PluginCase`) it proves that:

    * what it asks a seller is something the form can draw, and the `op` and `value` given fit it;
    * its condition is a question the database answers, on a store of its own;
    * it says nothing of another store's customers;
    * a value written as SQL is a value and no more.
  """

  use ExUnit.CaseTemplate

  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCommerce.Buyers.{Customer, SegmentFields, Segments}
  alias MishkaCommerce.Test.Factory

  @kinds [:number, :money, :text, :choice, :none]

  using opts do
    quote do: use(MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts]))
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"what it asks is something the form can draw", &asks/1},
      {"its condition is a question the database answers", &answers/1},
      {"a value written as SQL is a value", &no_sql/1}
    ]
  end

  defp asks(%{plugin: plugin, store: %{site: %{id: site_id}}} = checked) do
    assert %{kind: kind} = plugin.asks(site_id)
    assert kind in @kinds
    assert SegmentFields.problem([condition(checked)], site_id) == nil
  end

  defp answers(%{store: %{site: %{id: site_id}} = store} = checked) do
    Factory.create!(store, Customer, %{name: "A Buyer", email: "a.buyer@example.com"})
    condition = condition(checked)

    assert %{now: now, all: 1} = Segments.count([condition], site_id)
    assert now in 0..1

    ids = [condition] |> Segments.query(site_id) |> Ash.read!() |> Enum.map(& &1.site_id)
    assert Enum.all?(ids, &(&1 == site_id))
  end

  defp no_sql(%{plugin: plugin, store: %{site: %{id: site_id}}} = checked) do
    if plugin.asks(site_id).kind == :text do
      wrong = %{condition(checked) | "value" => "' OR 1=1 --"}
      assert %{now: 0} = Segments.count([wrong], site_id)
    end
  end

  defp condition(%{plugin: plugin} = checked) do
    %{
      "field" => plugin.__contract_values__().key,
      "op" => checked[:op],
      "value" => checked[:value]
    }
  end
end
