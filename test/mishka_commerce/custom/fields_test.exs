# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.FieldsTest do
  @moduledoc "The custom fields of a store: what one is, what a record may have in it, and who reads it."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Buyers, Catalogue, Custom, Sales}

  require Ash.Query

  alias MishkaCommerce.Custom.{Field, Fields, FieldValue}
  alias MishkaCommerce.Test

  @clear MishkaCommerce.Custom.Workers.ClearField

  setup do
    %{world: world() |> store(:kiln) |> person(:owner)}
  end

  defp adds(world, facts) do
    facts = Map.merge(%{record: :product, name: "Glaze"}, Map.new(facts))
    act(world, "adds a field", &MishkaCommerce.add_field(facts, as(&1)), keep: :added)
  end

  defp saves(world, name, facts) do
    act(world, "changes #{name}", fn world ->
      world |> read_field(name) |> MishkaCommerce.update_field(Map.new(facts), as(world))
    end)
  end

  defp read_field(world, name),
    do:
      MishkaCommerce.get_field!(thing(world, name).id, tenant: site_id(world), authorize?: false)

  defp does(world, name, what, fun),
    do: act(world, "#{what} #{name}", &fun.(read_field(&1, name), as(&1)))

  defp values(world, name) do
    id = thing(world, name).id

    FieldValue
    |> Ash.Query.filter(field_id == ^id)
    |> Ash.read!(tenant: site_id(world), authorize?: false)
  end

  defp shown(world, name, language \\ "en") do
    product =
      MishkaCommerce.public_product!(thing(world, name).id,
        tenant: site_id(world),
        load: [shop_fields: %{language: language}]
      )

    for field <- product.shop_fields, do: {field.name, field.said}
  end

  describe "a field" do
    test "gets a key from its name in any script, which no rename changes", %{world: world} do
      for {name, key} <- [
            {"Glaze", "custom.glaze"},
            {"Größe & Maß", "custom.grosse_mass"},
            {"Crème brûlée", "custom.creme_brulee"},
            {"رنگ لعاب", "custom.رنگ_لعاب"},
            {"2nd firing", "custom.f_2nd_firing"}
          ] do
        world = world |> adds(name: name, record: :variant) |> assert_ok()
        assert thing(world, :added).key == key
      end

      world = field(world, :glaze, record: :product, key: "custom.mine")
      world = world |> saves(:glaze, name: "Finish") |> assert_ok()
      assert %{name: "Finish", key: "custom.mine"} = read_field(world, :glaze)
    end

    test "has a key no other has in the store, and one that was typed is refused with whose it is",
         %{
           world: world
         } do
      world = world |> adds([]) |> assert_ok()
      second = world |> adds(record: :order) |> assert_ok()
      assert thing(second, :added).key == "custom.glaze_2"

      world |> adds(record: :customer, key: "custom.glaze") |> assert_refused("used by Glaze")
      world |> adds(name: "Other", key: "glaze") |> assert_refused("starts with custom.")
      world |> adds(name: "Other", key: "custom.9") |> assert_refused("starts with a letter")
      world |> store(:matcha) |> person(:owner) |> adds([]) |> assert_ok()
    end

    test "is refused without what its kind needs", %{world: world} do
      world |> adds(name: " ") |> assert_refused("required")
      world |> adds(kind: "nothing") |> assert_refused("not a kind")
      world |> adds(kind: "choice", choices: ["Oat"]) |> assert_refused("at least two")
      world |> adds(kind: "choice", choices: ["Oat", "oat"]) |> assert_refused("twice")
      world |> adds(places: []) |> assert_refused("at least one place")
      world = world |> adds([]) |> assert_ok()
      world |> adds(name: "GLAZE") |> assert_refused("another field")
      world = world |> adds(name: "Weight", kind: "number", translated: true) |> assert_ok()
      refute thing(world, :added).translated
    end

    test "is for who may extend the store, and never seen from another", %{world: world} do
      world = field(world, :glaze)

      world
      |> person(:seller, ["admin:dashboard:commerce:catalogue"])
      |> adds(name: "No")
      |> assert_forbidden()

      other = world |> store(:matcha) |> person(:owner)
      assert MishkaCommerce.list_fields!(as(other)) == []
      assert Fields.of(:product, site_id(other)) == []
      assert {:error, _} = MishkaCommerce.get_field(thing(world, :glaze).id, as(other))
    end

    test "moves among those of its record", %{world: world} do
      world = world |> field(:a) |> field(:b) |> field(:c) |> field(:other, record: :order)
      world |> does(:c, "moves", &MishkaCommerce.move_field(&1, 0, &2)) |> assert_ok()
      assert for(f <- Fields.of(:product, site_id(world)), do: f.name) == ["C", "A", "B"]
      world |> does(:c, "moves", &MishkaCommerce.move_field(&1, 9, &2)) |> assert_ok()
      assert for(f <- Fields.of(:product, site_id(world)), do: f.name) == ["A", "B", "C"]
    end

    test "is refused by a plugin with its own words", %{world: world} do
      Test.answer(store(world), "commerce:fields:before_save", fn
        %{field: %Field{name: "Glaze"}} -> {:refuse, "Glaze is kept elsewhere."}
        another -> {:ok, another}
      end)

      world |> adds([]) |> assert_refused("kept elsewhere")
      world |> adds(name: "Weight") |> assert_ok()
    end
  end

  describe "a value" do
    setup %{world: world}, do: %{world: live(world, :mug)}

    for {kind, value, kept} <- [
          {"text", " Warm water ", "Warm water"},
          {"number", "12.50", "12.5"},
          {"number", 100, "100"},
          {"yes_no", "true", true},
          {"date", "2026-12-02", "2026-12-02"},
          {"link", "https://example.com/care", "https://example.com/care"},
          {"amount", "40", %{"amount" => "40.00", "currency" => "USD"}}
        ] do
      test "of the kind #{kind}, given #{inspect(value)}, is kept as it means", %{world: world} do
        world
        |> field(:one, kind: unquote(kind))
        |> fills(:mug, %{"custom.one" => unquote(Macro.escape(value))})
        |> assert_ok()
        |> tap(&assert(custom(&1, :mug) == %{"custom.one" => unquote(Macro.escape(kept))}))
      end
    end

    for {kind, value, why} <- [
          {"number", "12.505", "two decimals"},
          {"number", "-1", "0 to"},
          {"number", "10000000", "9,999,999"},
          {"yes_no", "maybe", "yes or no"},
          {"date", "2026-02-30", "year, month and day"},
          {"link", "javascript:alert(1)", "https://"},
          {"link", "http://example.com", "https://"},
          {"text", String.duplicate("a", 501), "at most 500"},
          {"text", %{"en" => "x"}, "not a value"},
          {"file", "care.pdf", "media library"},
          {"amount", "forty", "USD"},
          {"amount", %{"amount" => "4", "currency" => "EUR"}, "USD"}
        ] do
      test "of the kind #{kind} is refused for #{inspect(value) |> String.slice(0, 40)}", %{
        world: world
      } do
        world
        |> field(:one, kind: unquote(kind))
        |> fills(:mug, %{"custom.one" => unquote(Macro.escape(value))})
        |> assert_refused(unquote(why))
        |> tap(&assert(custom(&1, :mug) == %{}))
      end
    end

    test "is one of the choices, and one taken out of the list stays where it is", %{world: world} do
      world = field(world, :glaze, kind: "choice", choices: ["Oat", "Moss", "Ink"])
      world |> fills(:mug, %{"custom.glaze" => "Blue"}) |> assert_refused("Oat, Moss, or Ink")
      world = world |> fills(:mug, %{"custom.glaze" => "Oat"}) |> assert_ok()
      world = world |> saves(:glaze, choices: ["Moss", "Ink"]) |> assert_ok()
      assert custom(world, :mug) == %{"custom.glaze" => "Oat"}

      world
      |> field(:care)
      |> fills(:mug, %{"custom.glaze" => "Oat", "custom.care" => "Gently"})
      |> assert_ok()
    end

    test "goes over what is there, and an unknown one is refused", %{world: world} do
      world = world |> field(:a) |> field(:b) |> fills(:mug, %{"custom.a" => "1"}) |> assert_ok()
      world = world |> fills(:mug, %{"custom.b" => "2"}) |> assert_ok()
      assert custom(world, :mug) == %{"custom.a" => "1", "custom.b" => "2"}
      world = world |> fills(:mug, %{"custom.a" => ""}) |> assert_ok()
      assert custom(world, :mug) == %{"custom.b" => "2"}
      world |> fills(:mug, %{"custom.none" => "x"}) |> assert_refused("no such field")
    end

    test "is needed where the store says so, on a new product too", %{world: world} do
      world = field(world, :glaze, needed: true)
      world |> fills(:mug, %{}) |> assert_refused("Glaze is needed")
      world |> fills(:mug, %{"custom.glaze" => "Oat"}) |> assert_ok()

      act(world, "makes a product", fn world ->
        MishkaCommerce.create_product(%{content: %{texts: [words(world, :cup)]}}, as(world))
      end)
      |> assert_refused("Glaze is needed")

      act(
        world,
        "saves a product without a word of its fields",
        &MishkaCommerce.update_product(thing(&1, :mug), %{type: "Mugs"}, as(&1))
      )
      |> assert_ok()
    end

    test "is said in each language, and a visitor gets theirs or the first there is", %{
      world: world
    } do
      world = world |> speaks(["en", "fa"]) |> field(:care, translated: true, places: [:shop])

      world =
        world |> fills(:mug, %{"custom.care" => %{"en" => "Gently", "fa" => ""}}) |> assert_ok()

      assert custom(world, :mug) == %{"custom.care" => %{"en" => "Gently"}}
      assert shown(world, :mug, "fa") == [{"Care", "Gently"}]

      world =
        world
        |> fills(:mug, %{"custom.care" => %{"en" => "Gently", "fa" => "آرام"}})
        |> assert_ok()

      world = saves(world, :care, texts: [%{language: "fa", name: "نگهداری"}])
      assert shown(world, :mug, "fa") == [{"نگهداری", "آرام"}]
      world |> fills(:mug, %{"custom.care" => %{"de" => "x"}}) |> assert_refused("language")
    end

    test "is on a variant, an order, a customer and a collection too", %{world: world} do
      world =
        world
        |> field(:batch, record: :variant)
        |> field(:po, record: :order)
        |> field(:studio, record: :customer)
        |> field(:season, record: :collection)
        |> then(&thing(&1, :small, variant(&1, :mug)))
        |> sold(:order)
        |> customer(:mara)
        |> collection(:winter)

      for {name, record, key} <- [
            {:small, :variant, "custom.batch"},
            {:order, :order, "custom.po"},
            {:mara, :customer, "custom.studio"},
            {:winter, :collection, "custom.season"}
          ] do
        world = world |> fills(name, %{key => "One"}) |> assert_ok()
        assert custom(world, name, record)[key] == "One"
      end

      assert %{variant: 1, order: 1, customer: _, collection: 1, product: 1} =
               MishkaCommerce.Custom.Carriers.counts(site_id(world))
    end

    test "of a variant is saved with its product", %{world: world} do
      world = field(world, :batch, record: :variant, needed: true)
      %{id: id} = variant(world, :mug)

      save = fn world, custom ->
        content = %{variants: [%{id: id, custom: custom}]}

        act(
          world,
          "saves",
          &MishkaCommerce.update_product(thing(&1, :mug), %{content: content}, as(&1))
        )
      end

      world |> save.(%{}) |> assert_refused("Batch is needed")
      world |> save.(%{"custom.batch" => "B-1"}) |> assert_ok()
      assert %{custom: %{"custom.batch" => "B-1"}} = variant(world, :mug)
    end
  end

  describe "away and back" do
    setup %{world: world} do
      world =
        world
        |> field(:care, places: [:editor, :shop])
        |> live(:mug)
        |> fills(:mug, %{"custom.care" => "Gently"})

      %{world: assert_ok(world)}
    end

    test "an archived field shows nowhere, and comes back with its values", %{world: world} do
      assert shown(world, :mug) == [{"Care", "Gently"}]
      world = world |> does(:care, "archives", &MishkaCommerce.archive_field/2) |> assert_ok()
      assert shown(world, :mug) == []
      assert Fields.of(:product, site_id(world)) == []
      world |> fills(:mug, %{"custom.care" => "Other"}) |> assert_refused("no such field")
      world = world |> field(:next) |> fills(:mug, %{"custom.next" => "1"}) |> assert_ok()
      world = world |> does(:care, "restores", &MishkaCommerce.restore_field/2) |> assert_ok()
      assert shown(world, :mug) == [{"Care", "Gently"}]
    end

    test "only an archived one is deleted for good, and a job takes its values away", %{
      world: world
    } do
      world
      |> does(:care, "erases", &MishkaCommerce.erase_field/2)
      |> assert_refused("put it away")

      world = does(world, :care, "archives", &MishkaCommerce.archive_field/2)
      world = world |> does(:care, "erases", &MishkaCommerce.erase_field/2) |> assert_ok()
      assert custom(world, :mug) == %{"custom.care" => "Gently"}
      %{id: id} = thing(world, :care)
      assert_job(world, @clear, %{primary_key: %{id: id}})
      assert %{failure: 0} = AshOban.Test.schedule_and_run_triggers({Field, :clear})
      assert custom(world, :mug) == %{}
      assert MishkaCommerce.list_fields!(as(world)) == []
      world |> fills(:mug, %{}) |> assert_ok()
    end
  end

  describe "the copy a filter asks" do
    test "follows every write, a copy of the product and its deletion", %{world: world} do
      world =
        world |> live(:mug) |> field(:weight, kind: "number") |> field(:care, translated: true)

      world = fills(world, :mug, %{"custom.weight" => "12.5", "custom.care" => "WARM water"})
      assert [%{number: number, words: nil}] = values(world, :weight)
      assert Decimal.equal?(number, "12.5")
      assert [%{words: "warm water"}] = values(world, :care)

      copy = MishkaCommerce.duplicate_product!(thing(world, :mug).id, as(world))
      assert length(values(world, :weight)) == 2
      :ok = MishkaCommerce.delete_product(copy, as(world))
      assert length(values(world, :weight)) == 1
      fills(world, :mug, %{"custom.weight" => nil})
      assert values(world, :weight) == []

      assert Fields.filled(site_id(world)) == %{
               thing(world, :weight).id => 0,
               thing(world, :care).id => 1
             }
    end
  end

  test "a visitor reads what the store put on the shop, and never the rest", %{world: world} do
    world =
      world
      |> field(:care, places: [:shop])
      |> field(:supplier, places: [:editor, :api])
      |> live(:mug)
      |> fills(:mug, %{"custom.care" => "Gently", "custom.supplier" => "Secret"})

    product =
      MishkaCommerce.public_product!(thing(world, :mug).id,
        tenant: site_id(world),
        load: [:shop_fields]
      )

    assert %Ash.ForbiddenField{} = product.custom
    assert [%{said: "Gently"}] = product.shop_fields
  end
end
