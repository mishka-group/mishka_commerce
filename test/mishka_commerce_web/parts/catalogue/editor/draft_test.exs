# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.Editor.DraftTest do
  use ExUnit.Case, async: true

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Amount
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.{Check, Draft}

  @about %{currency: "USD", languages: ["en", "fa"], variant_kind: nil}

  defp ok({:ok, draft}), do: draft

  defp sized do
    draft = ["en", "fa"] |> Draft.new() |> Draft.add_option() |> ok()

    draft
    |> Draft.merge(%{"options" => %{"o1" => %{"name" => "Size"}}})
    |> Draft.add_values("o1", "S, M")
    |> ok()
  end

  # As it is once saved: the rows have ids.
  defp saved(draft) do
    Map.update!(draft, "variants", fn rows -> Enum.map(rows, &%{&1 | "id" => &1["key"]}) end)
  end

  defp labels(draft),
    do: Enum.map(draft["variants"], &(&1 |> Draft.label(draft) |> Localized.unmark()))

  describe "options" do
    test "the values of an option make the variants, and the first keeps what was typed" do
      draft =
        ["en"]
        |> Draft.new()
        |> Draft.merge(%{"variants" => %{"n1" => %{"price" => "28", "sku" => "MUG"}}})
        |> Draft.add_option()
        |> ok()
        |> Draft.add_values("o1", "Oat, Moss ,oat,,")
        |> ok()

      assert labels(draft) == ["Oat", "Moss"]

      assert [%{"sku" => "MUG", "price" => "28"}, %{"sku" => "", "price" => "28"}] =
               draft["variants"]
    end

    test "a value more keeps the price, the code and the row of every variant there is" do
      typed = %{
        "n1" => %{"price" => "10", "sku" => "A"},
        "n2" => %{"price" => "20", "sku" => "B"}
      }

      draft = sized() |> Draft.merge(%{"variants" => typed}) |> saved()
      more = draft |> Draft.add_values("o1", "L") |> ok()

      assert Enum.take(more["variants"], 2) == draft["variants"]
      assert %{"id" => nil, "price" => "10", "sku" => ""} = List.last(more["variants"])
    end

    test "an option more gives its first value to the variants there are" do
      draft = sized() |> saved() |> Draft.add_option() |> ok()
      more = draft |> Draft.add_values("o2", "Oat, Moss") |> ok()

      assert labels(more) == ["S / Oat", "S / Moss", "M / Oat", "M / Moss"]
      assert Enum.map(more["variants"], & &1["id"]) == ["n1", nil, "n2", nil]
    end

    test "taking a saved variant away asks first, and one that was never saved does not" do
      assert {:ask, [%{"key" => "n2"}], left} =
               sized() |> saved() |> Draft.remove_value("o1", "M")

      assert labels(left) == ["S"]
      assert {:ok, _draft} = Draft.remove_value(sized(), "o1", "M")
      assert {:ask, [_one], %{"options" => []}} = sized() |> saved() |> Draft.remove_option("o1")
    end

    test "a photo of a variant that goes shows every variant again" do
      media = %{id: "m", relative_path: "/a.png"}
      draft = sized() |> Draft.add_photo(media) |> ok()
      draft = Draft.merge(draft, %{"photos" => %{"p1" => %{"shows" => "n2", "alt" => "A mug"}}})

      assert [%{"shows" => "n2"}] = draft["photos"]
      assert {:ok, %{"photos" => [%{"shows" => ""}]}} = Draft.remove_value(draft, "o1", "M")
    end

    test "more than a product may have is refused with a sentence" do
      many = Enum.map_join(1..13, ",", &"v#{&1}")
      draft = sized() |> Draft.add_option() |> ok()
      assert {:refuse, sentence} = Draft.add_values(draft, "o2", many)
      assert sentence =~ "26"
      assert {:refuse, slash} = Draft.add_values(draft, "o2", "S/M")
      assert slash =~ "slash"
    end
  end

  test "the browser fills cells and makes no row" do
    draft = sized()

    hostile = %{
      "variants" => %{"n9" => %{"price" => "1"}, "n1" => %{"id" => "x", "price" => ["1"]}},
      "texts" => %{"de" => %{"name" => "x"}, "en" => %{"_unused_name" => "", "state" => "live"}},
      "photos" => "x"
    }

    assert Draft.merge(draft, hostile) == draft
    assert Draft.merge(draft, "x") == draft
  end

  test "one amount is set for every variant, but a cost nobody may see" do
    draft = Map.update!(sized(), "variants", fn [one, two] -> [one, %{two | "cost" => nil}] end)
    all = draft |> Draft.apply_to_all(%{"price" => "5", "cost" => "2", "grams" => " "}) |> ok()

    assert [%{"price" => "5", "cost" => "2"}, %{"price" => "5", "cost" => nil}] = all["variants"]
  end

  test "rows move by one place and stay within the list" do
    draft = %{Draft.new([]) | "related" => for(key <- ~w(a b c), do: %{"key" => key})}
    keys = fn {:ok, draft} -> Enum.map_join(draft["related"], & &1["key"]) end

    assert keys.(Draft.move(draft, "related", "c", "earlier")) == "acb"
    assert keys.(Draft.move(draft, "related", "a", "earlier")) == "abc"
    assert keys.(Draft.move(draft, "related", "c", "first")) == "cab"
    assert keys.(Draft.move(draft, "related", "z", "later")) == "abc"
  end

  describe "somebody saved in between" do
    test "what only they changed is taken in, and what both did stays as typed here" do
      base = saved(sized())

      mine =
        Draft.merge(base, %{
          "variants" => %{"n1" => %{"price" => "11"}},
          "texts" => %{"en" => %{"name" => "Mine"}}
        })

      theirs =
        base
        |> Draft.merge(%{
          "variants" => %{"n1" => %{"price" => "12", "sku" => "NEW"}},
          "texts" => %{"en" => %{"name" => "Theirs", "tagline" => "A line"}}
        })
        |> Draft.add_values("o1", "L")
        |> ok()
        |> saved()

      {merged, clashes} = Draft.meanwhile(base, mine, theirs)
      assert %{"name" => "Mine", "tagline" => "A line"} = merged["texts"]["en"]
      assert [%{"price" => "11", "sku" => "NEW"}, _m, %{"key" => "n3"}] = merged["variants"]

      assert Enum.sort(clashes) == [
               {"texts", "en", "name", "Theirs"},
               {"variants", "n1", "price", "12"}
             ]
    end

    test "a row they took away goes when it was left alone here, and stays as a new one when not" do
      base = saved(sized())
      mine = Draft.merge(base, %{"variants" => %{"n2" => %{"price" => "11"}}})
      {:ask, _lost, theirs} = Draft.remove_value(base, "o1", "M")

      assert {%{"variants" => [%{"key" => "n1"}]}, []} = Draft.meanwhile(base, base, theirs)
      assert {%{"variants" => [_s, kept]}, _none} = Draft.meanwhile(base, mine, theirs)
      assert %{"key" => "n2", "id" => nil} = kept
    end

    test "a photo they added stays when the only one of before was taken away here" do
      [old, new] = for key <- ["p1", "p2"], do: %{"key" => key, "id" => key, "alt" => ""}
      base = %{sized() | "photos" => [old]}

      assert {%{"photos" => [^new]}, []} =
               Draft.meanwhile(base, %{base | "photos" => []}, %{base | "photos" => [old, new]})
    end

    test "the same price typed in another way is no change of two people" do
      base = saved(sized())
      price = &Draft.merge(base, %{"variants" => %{"n1" => %{"price" => &1}}})
      assert {_draft, []} = Draft.meanwhile(base, price.("15"), price.("15.00"))
    end
  end

  describe "what a save is given" do
    test "amounts are read in the money of the store, and units and weights as whole numbers" do
      typed = %{
        "n1" => %{
          "price" => "1,234.50",
          "before" => "",
          "grams" => "350",
          "stock" => "7",
          "active" => "false"
        }
      }

      draft =
        Draft.merge(sized(), %{"variants" => typed, "texts" => %{"en" => %{"name" => "Mug"}}})

      content = Check.content(draft, @about)

      assert [
               %{price: price, compare_at: nil, weight_grams: 350, active: false} =
                 one,
               _m
             ] = content.variants

      assert price == Amount.of("USD", "1234.50")
      assert one.option_values == %{"Size" => "S"}
      refute is_map_key(one, :id)
      assert Check.stock(draft) == %{%{"Size" => "S"} => 7}
    end

    test "a language with no word in it is left out, and an option nobody filled in is not one" do
      draft = sized() |> Draft.add_option() |> ok()
      content = Check.content(draft, @about)

      assert [%{language: "en"} = main] = content.texts
      refute is_map_key(main, :state)
      assert [%{name: "Size", values: ["S", "M"]}] = content.options

      both = Draft.merge(draft, %{"texts" => %{"fa" => %{"tagline" => "گلی"}}})

      assert [_en, %{language: "fa", state: :draft, name: nil}] =
               Check.content(both, @about).texts
    end

    test "what cannot be read is said at once, and what is empty only once a save was refused" do
      draft =
        Draft.merge(sized(), %{"variants" => %{"n1" => %{"price" => "abc", "grams" => "1.5"}}})

      assert %{variants_grid: wrong} = typing = Check.mistakes(draft, @about, :typing)
      assert Enum.map(wrong, &elem(&1, 0)) == ["n1.price", "n1.grams"]
      refute is_map_key(typing, :draft)
      assert %{draft: [{"en.name", _sentence}]} = Check.mistakes(draft, @about, :save)
    end

    test "money with no decimals takes none" do
      draft = Draft.merge(sized(), %{"variants" => %{"n1" => %{"price" => "10.5"}}})
      about = %{@about | currency: "JPY"}
      assert %{variants_grid: [{"n1.price", sentence}]} = Check.mistakes(draft, about, :typing)
      assert sentence =~ "no decimals"
    end

    test "what a buyer still needs is said with the place of its box" do
      draft = Draft.new(["en"])

      assert [%{what: :name}, %{what: :price}, %{what: :photo, to: to}] =
               Check.missing(draft, @about, "editor")

      assert to == "editor-form_photos_box-add"
    end

    test "a refusal of the save goes to its cell" do
      draft = sized()
      error = %{path: [:content, :variants, 1], field: :sku, message: "is there twice", vars: []}

      assert %{variants_grid: [{"n2.sku", "SKU is there twice"}]} =
               Check.refused([error], draft, @about)

      list = %{error | path: [:content, :variants], field: :variants, message: "hold units"}
      assert %{variants_grid: ["Variants hold units"]} = Check.refused([list], draft, @about)
    end
  end
end
