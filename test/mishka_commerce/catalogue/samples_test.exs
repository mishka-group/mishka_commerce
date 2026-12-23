# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.SamplesTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue

  alias MishkaCommerce.Catalogue
  alias MishkaCommerce.Dev.{Sample, Samples}

  @moduledoc "The store as the seed opens it, with no team and no setting of the node."

  defp sample(world, key) do
    %Sample{
      site_id: site_id(world),
      store: Samples.store(key),
      people: %{},
      actor: world |> person(:owner) |> person(),
      now: DateTime.utc_now(),
      progress: fn _line -> :ok end
    }
  end

  defp filled(name, facts \\ []) do
    world = world() |> store(name, facts)
    for _two <- 1..2, do: picture(world)
    sample = sample(world, to_string(name))
    {world, sample, Catalogue.Samples.run(sample)}
  end

  for {name, live, draft, variants} <- [{:kiln, 9, 1, 23}, {:matcha, 8, 0, 10}, {:dar, 6, 0, 12}] do
    test "#{name} has its products of the design, by the real actions, once" do
      {world, sample, filled} = filled(unquote(name))
      products = unquote(live + draft)
      assert filled == %{made: products, kept: 0}

      assert %{live: unquote(live), draft: unquote(draft), variants: unquote(variants)} =
               Catalogue.counts(as(person(world, :owner)))

      assert Catalogue.Samples.run(sample) == %{made: 0, kept: products}
    end
  end

  test "the teapot ships 21 days after today, by the clock of its store" do
    zone = another_day()
    {world, _sample, _filled} = filled(:kiln, time_zone: zone)

    [teapot] =
      world
      |> person(:owner)
      |> as()
      |> MishkaCommerce.list_products!()
      |> Enum.filter(&(&1.sold_out_way == :pre_order))

    assert teapot.pre_order_ship_by ==
             zone |> DateTime.now!() |> DateTime.to_date() |> Date.add(21)
  end

  test "the starter set is made of four products, and the teapot is sold ahead" do
    {world, _sample, _filled} = filled(:matcha)

    products =
      MishkaCommerce.list_products!([load: [:is_set, :parts]] ++ as(person(world, :owner)))

    assert [%{parts: [_tea, _whisk, _scoop, _bowl], status: :live}] =
             Enum.filter(products, & &1.is_set)

    {world, _sample, _filled} = filled(:kiln)

    ways =
      world
      |> person(:owner)
      |> as()
      |> MishkaCommerce.list_products!()
      |> Enum.map(& &1.sold_out_way)

    assert Enum.count(ways, &(&1 == :pre_order)) == 1
    assert Enum.count(ways, &(&1 == :tell_me)) == 2
  end

  for {name, hand, rule, menu} <- [{:kiln, 4, 2, 3}, {:matcha, 3, 1, 3}, {:dar, 2, 2, 2}] do
    test "#{name} has its collections of the design, once, each with what fits it" do
      {world, sample, _filled} = filled(unquote(name))
      made = unquote(hand + rule)
      assert Catalogue.CollectionSamples.run(sample) == %{made: made, kept: 0}
      assert Catalogue.CollectionSamples.run(sample) == %{made: 0, kept: made}

      collections = MishkaCommerce.list_collections!(as(person(world, :owner)))
      assert Enum.count(collections, &(&1.kind == :hand)) == unquote(hand)
      assert Enum.count(collections, & &1.in_menu) == unquote(menu)

      # Two rules also ask that a product is not sold out, and this store has no stock yet.
      full = Enum.reject(collections, &match?([_price, _stock], &1.rules))
      counts = Catalogue.Collections.standings(full)
      assert Enum.all?(full, &(counts[&1.id].count > 0))
    end
  end
end
