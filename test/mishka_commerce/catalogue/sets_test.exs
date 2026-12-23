# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.SetsTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.{Bundle, ToSell}
  alias MishkaCommerce.Events

  defp shop do
    world()
    |> store(:matcha)
    |> person(:owner)
    |> live(:tea, price: 3200)
    |> live(:whisk, price: 4800)
    |> live(:bowl, price: 9800, options: [%{name: "Glaze", values: ["White", "Black"]}])
  end

  defp part(world, name, units), do: %{part_variant_id: variant(world, name).id, quantity: units}

  defp saves(world, name, parts) do
    act(world, "saves the set", fn world ->
      save(world, name, %{content: %{parts: Enum.map(parts, fn {n, q} -> part(world, n, q) end)}})
    end)
  end

  test "it sells what its scarcest part allows, and says which part that is" do
    world = live(shop(), :box, parts: [tea: 1, whisk: 2], price: 9000)
    [tea, whisk, bowl, box] = Enum.map([:tea, :whisk, :bowl, :box], &variant(world, &1).id)
    stock = fn units -> fn _ids, _site_id -> units end end
    of = &ToSell.of([tea, bowl, box], site_id(world), stock.(&1))

    assert %{
             ^tea => %{units: 30, held_back_by: nil},
             ^bowl => %{units: 2},
             ^box => %{units: 3, held_back_by: ^whisk}
           } = of.(%{tea => 30, whisk => 7, bowl => 2})

    assert %{^box => %{units: 1, held_back_by: ^tea}} = of.(%{tea => 1, whisk => 7})
    assert %{^box => %{units: 0}} = of.(%{tea => 30, whisk => 1})
    assert %{^box => %{units: 0, held_back_by: ^whisk}} = of.(%{tea => 30})
  end

  test "a part that was never on a shelf leaves none of it, and one that is not counted never runs out" do
    world = live(shop(), :box, parts: [tea: 1], price: 9000)
    id = variant(world, :box).id
    tea = variant(world, :tea).id
    assert ToSell.of([id], site_id(world)) == %{id => %{units: 0, held_back_by: tea}}

    world = live(world, :lesson, count_stock: false)
    lesson = variant(world, :lesson).id
    units = fn _ids, _site_id -> %{lesson => 0} end
    assert %{^lesson => %{units: nil}} = ToSell.of([lesson], site_id(world), units)
  end

  test "however many are asked about, the queries are the same" do
    world = live(shop(), :box, parts: [tea: 1, whisk: 2], price: 9000)
    ask = fn names -> ToSell.of(Enum.map(names, &variant(world, &1).id), site_id(world)) end

    {_one, one} = MishkaCommerce.Test.queries(fn -> ask.([:box]) end)
    {_all, all} = MishkaCommerce.Test.queries(fn -> ask.([:box, :tea, :whisk, :bowl]) end)
    # `variant/2` reads two rows for each name of its own.
    assert all - one <= 3 * 2
  end

  test "its price follows its parts, less its percent, and never while it has its own" do
    world =
      shop()
      |> draft(:own, parts: [tea: 1, whisk: 1], price: 7000)
      |> draft(:box,
        parts: [tea: 1, whisk: 2],
        set_price_way: :parts,
        set_percent_off: 15,
        price: nil
      )

    price = &Amount.plain(variant(&1, &2).price)
    assert price.(world, :box) == "10880"

    world =
      world
      |> act("a part costs more", fn world ->
        MishkaCommerce.reprice_variant(
          variant(world, :tea),
          %{price: money_of(world, 3333)},
          as(world)
        )
      end)
      |> assert_ok()

    # The tea and the set that follows it, each once.
    updated = Events.product_updated()
    assert [_tea, _box] = for(%{kind: :told, event: ^updated} = told <- world.news, do: told)

    # (3333 + 2 * 4800) * 0.85 = 10993.05
    assert price.(world, :box) == "10993"
    assert price.(world, :own) == "7000"

    assert refresh(world, :box) |> thing(:box) |> Map.fetch!(:version) >
             thing(world, :box).version

    world =
      act(world, "a part costs less, by its editor", fn world ->
        rows = [%{id: variant(world, :whisk).id, price: 1000}]
        save(world, :whisk, %{content: %{variants: rows}})
      end)
      |> assert_ok()

    assert price.(world, :box) == "4533"

    world
    |> act("types a price on the set", fn world ->
      MishkaCommerce.reprice_variant(
        variant(world, :box),
        %{price: money_of(world, 1)},
        as(world)
      )
    end)
    |> assert_refused("follows the parts")
  end

  test "it has one variant and up to 12 parts that are sold on their own" do
    world =
      shop()
      |> draft(:box, parts: [tea: 1])
      |> live(:old)
      |> live(:lesson, count_stock: false)
      |> draft(:new)
      |> act("archives", &MishkaCommerce.archive_product(thing(&1, :old), as(&1)))

    for {name, parts, sentence} <- [
          {:bowl, [tea: 1], "one variant and no options"},
          {:new, [box: 1], "a set itself"},
          {:new, [new: 1], "the set itself"},
          {:new, [old: 1], "archived"},
          {:new, [lesson: 1], "count its stock"},
          {:new, [tea: 1, tea: 2], "twice"},
          {:new, [tea: 0], "quantity"},
          {:new, [tea: 100], "quantity"},
          {:tea, [whisk: 1], "a part of a set"},
          {:new, List.duplicate({:tea, 1}, 13), "at most"}
        ] do
      world |> saves(name, parts) |> assert_refused(sentence)
    end
  end

  test "a part can't go while its set needs it, and the set lets it go" do
    world = draft(shop(), :box, parts: [tea: 1])

    for function <- [:archive_product, :delete_product] do
      world
      |> act("#{function}", &apply(MishkaCommerce, function, [thing(&1, :tea), as(&1)]))
      |> assert_refused("take it out of the set first")
    end

    world
    |> act("no set any more", &save(&1, :box, %{content: %{parts: []}}))
    |> assert_ok()
    |> act("deletes", &MishkaCommerce.delete_product(thing(&1, :tea), as(&1)))
    |> assert_ok()

    assert Ash.count!(Bundle, tenant: site_id(world), authorize?: false) == 0
  end
end
