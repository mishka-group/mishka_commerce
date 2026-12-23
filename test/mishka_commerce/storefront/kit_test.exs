# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.KitTest do
  @moduledoc "The bundle is what its sources make, and every block says what it takes."

  use ExUnit.Case, async: true

  alias MishkaCommerce.KitSource
  alias MishkaCommerce.Storefront.{BlockSource, Kit, Pages}

  @sources "priv/kit_src"

  setup_all do
    %{
      components: Kit.bundle_path() |> File.read!() |> Jason.decode!() |> Map.fetch!("components")
    }
  end

  test "the bundle is made of its sources: mix mishka_commerce.kit.build" do
    assert File.read!(Kit.bundle_path()) == KitSource.bundle(@sources)
  end

  test "every block and attribute says what it is, and none is required", %{
    components: components
  } do
    for %{"name" => name} = component <- components do
      assert String.starts_with?(name, "commerce-")
      assert String.length(component["description"]) > 20, name

      for %{"name" => attr, "type" => type, "opts" => opts} <- component["attrs"],
          type != "global" do
        assert is_binary(opts["doc"]), "#{name} #{attr} says nothing"
        assert is_map_key(opts, "default"), "#{name} #{attr} has no default"
      end
    end
  end

  test "a block draws every attribute it takes and takes every one it draws", %{
    components: components
  } do
    for %{"name" => name, "template" => template} = component <- components do
      code = Enum.map_join([%{"code" => template} | component["helpers"]], "\n", & &1["code"])
      taken = for %{"name" => attr} <- component["attrs"] ++ component["slots"], do: attr

      drawn =
        ~r/@([a-z_]+)/
        |> Regex.scan(template, capture: :all_but_first)
        |> List.flatten()
        |> Enum.uniq()

      assert drawn -- taken == [], "#{name} draws what it does not take"
      read = ~r/[@.:]([a-z_]+)/ |> Regex.scan(code, capture: :all_but_first) |> List.flatten()
      visitor = Enum.map(BlockSource.visitor_attrs(), & &1["name"])
      assert (taken -- read) -- visitor == [], "#{name} takes what it never reads"
    end
  end

  test "the one input of the shop is commerce-field", %{components: components} do
    for %{"name" => name, "template" => template} <- components, name != "commerce-field" do
      refute template =~ ~r/<(input|select|textarea)\b/, name
    end
  end

  test "a colour is the theme's, each with its dark one", %{components: components} do
    for %{"name" => name, "template" => template} <- components do
      refute template =~
               ~r/(bg|text|border)-(gray|zinc|slate|neutral|white|black|red|green|blue)\b/,
             name

      refute template =~ ~r/#[0-9a-fA-F]{3,8}\b/, name
      assert template =~ "dark:", name
    end
  end

  test "a side is the start or the end, so the shop turns with its language", %{
    components: components
  } do
    for %{"name" => name, "template" => template} <- components do
      refute template =~ ~r/[\s"](m|p)[lr]-|[\s"](left|right)-|text-(left|right)/, name
    end
  end

  test "what a seller wrote keeps its own direction: a size, a value and a name stand in a bdi",
       %{
         components: components
       } do
    for %{"name" => name, "template" => template} <- components do
      bare =
        ~r/(?<!=)(?<!<bdi>)\{@?(?:[a-z_]+\.)*(?:name|tagline|note|label|value|chosen|title|heading)\}/
        |> Regex.scan(template)
        |> List.flatten()

      assert bare == [], "#{name} writes #{inspect(bare)} in the direction of the page"
    end
  end

  test "each block of a page is in the kit" do
    names = Enum.map(Kit.blocks(), & &1.name)
    for %{blocks: blocks} <- Pages.kinds(), do: assert(blocks -- names == [])
    for %{dependencies: needs} <- Kit.blocks(), do: assert(needs -- names == [])
  end

  test "the words have the same places to fill in every language" do
    for {key, said} <- Kit.words(), {_language, text} <- said do
      assert places(text) == places(key), text
    end
  end

  test "a language Commerce ships has every word, and one it does not ship is told apart" do
    for language <- ~w(en en-GB es es-MX ar fa ja), do: assert(Kit.ships?(language), language)
    for language <- ~w(th de zh-Hant), do: refute(Kit.ships?(language), language)
  end

  test "each page of rules has a text to start from" do
    for slug <- ~w(refunds privacy terms delivery) do
      assert [%{title: _title, text: text} | _] =
               Kit.policy(slug, %{name: "Kiln", language: "xx"})

      refute text =~ "%{"
    end
  end

  defp places(text) do
    ~r/(?:%\{|\$)(\w+)/
    |> Regex.scan(text, capture: :all_but_first)
    |> Enum.uniq()
    |> Enum.sort()
  end
end
