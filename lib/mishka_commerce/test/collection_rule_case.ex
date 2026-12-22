# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.CollectionRuleCase do
  @moduledoc """
  What every rule of a collection keeps (`MishkaCommerce.Plugin.CollectionRule`), ours and anybody's, as one line:

      defmodule MyShop.RatingTest do
        use MishkaCommerce.Test.CollectionRuleCase,
          plugin: MyShop.Rating,
          op: "at_least",
          value: 4,
          async: true
      end

  On top of what every plugin of Commerce keeps (`MishkaCommerce.Test.PluginCase`) it proves that:

    * what it asks a seller is something the form can draw, and the `op` and `value` given fit it;
    * its condition is a question the database answers, on a store of its own;
    * it says nothing of another store's products;
    * a value written as SQL is a value and no more.
  """

  use ExUnit.CaseTemplate

  @behaviour MishkaCommerce.Test.PluginCase

  import MishkaCommerce.Test.Catalogue, only: [live: 2]
  import MishkaCommerce.Test.World, only: [world: 0, store: 2]

  alias MishkaCommerce.Catalogue.{Collection, CollectionFields, Collections}
  alias MishkaCommerce.Test.Conditions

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

  defp asks(checked), do: Conditions.drawn!(checked, CollectionFields)

  defp answers(%{store: %{site: %{id: site_id}} = store} = checked) do
    live(%{world() | stores: %{here: store}, here: :here}, :mug)
    world() |> store(:another) |> live(:whisk)

    collection = collection([Conditions.condition(checked)], site_id)

    assert %{live: 1, all: all, each: [all]} = Collections.fits(collection)
    assert all in 0..1

    found = collection |> Collections.query() |> Ash.read!()
    assert Enum.all?(found, &(&1.site_id == site_id))
  end

  defp no_sql(%{store: %{site: %{id: site_id}}} = checked),
    do: Conditions.value_only!(checked, &Collections.fits(collection([&1], site_id)).all)

  defp collection(rules, site_id),
    do: %Collection{kind: :rule, match: :all, sort: :newest, rules: rules, site_id: site_id}
end
