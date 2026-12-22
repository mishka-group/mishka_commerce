# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Catalogue do
  @moduledoc """
  The catalogue's verbs for a test that is a pipe (`MishkaCommerce.Test.World`):

      import MishkaCommerce.Test.Catalogue

      world()
      |> store(:kiln)
      |> live(:mug, options: [%{name: "Size", values: ["S", "L"]}], price: 2800)
      |> live(:whisk)
      |> live(:gift_box, parts: [mug: 1, whisk: 2])

  A product is made through its real action, as the system, and kept under its name; `variant/3` finds
  one of its variants. Its name is the word it is kept under and a number, so every test has its own.
  """

  import MishkaCommerce.Test.Factory
  import MishkaCommerce.Test.World

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCore.Test.Factory
  alias MishkaCommerce.Catalogue.{Collection, Collections, Product}
  alias MishkaCommerce.Test.World

  @parts [:texts, :options, :variants, :photos, :related]

  @doc """
  A draft with a name in the store's main language, a photo and a price on each variant.

  `facts` are the product's own fields and its lists (`MishkaCommerce.Catalogue.Content`), and two short
  ways: `price:`, the price of every variant (2000), and `parts:`, the things a set is made of with
  their units, `[mug: 1, whisk: 2]`, a product's name or a `{name, option values}`.
  """
  @spec draft(World.t(), atom(), keyword()) :: World.t()
  def draft(world, name, facts \\ []) do
    {price, facts} = Keyword.pop(facts, :price, 2000)
    {parts, facts} = Keyword.pop(facts, :parts)
    {lists, facts} = Keyword.split(facts, @parts)

    content =
      %{texts: [words(world, name)], photos: [%{media_id: picture(world)}]}
      |> Map.merge(Map.new(lists))
      |> with_parts(parts, world)

    product = create!(world, Product, facts |> Map.new() |> Map.put(:content, content))
    world |> thing(name, priced(world, product, price)) |> refresh(name)
  end

  defp with_parts(content, nil, _world), do: content

  defp with_parts(content, parts, world) do
    parts =
      Enum.map(parts, fn {part, units} ->
        %{part_variant_id: part_variant(world, part).id, quantity: units}
      end)

    Map.put(content, :parts, parts)
  end

  defp part_variant(world, {name, values}), do: variant(world, name, values)
  defp part_variant(world, name), do: variant(world, name)

  defp priced(_world, product, nil), do: product

  defp priced(world, product, price) do
    variants =
      for variant <- variants(world, product), is_nil(variant.price_minor) do
        %{id: variant.id, price_minor: price}
      end

    case variants do
      [] -> product
      some -> save!(world, product, %{variants: some ++ kept(world, product, some)})
    end
  end

  defp kept(world, product, some) do
    ids = Enum.map(some, & &1.id)
    for %{id: id} <- variants(world, product), id not in ids, do: %{id: id}
  end

  defp save!(world, product, content) do
    MishkaCommerce.update_product!(product, %{content: content},
      tenant: site_id(world),
      authorize?: false
    )
  end

  @doc "A product as `draft/3` makes it, set live."
  @spec live(World.t(), atom(), keyword()) :: World.t()
  def live(world, name, facts \\ []) do
    world = draft(world, name, facts)
    opts = [tenant: site_id(world), authorize?: false]
    thing(world, name, MishkaCommerce.publish_product!(thing(world, name), %{}, opts))
  end

  @doc """
  A collection kept under `name`: with `products: [:mug, :bowl]` one by hand in that order, with
  `rules: [{"price", "under", 3000}]` one that fills itself. The other `facts` are its own fields.
  """
  @spec collection(World.t(), atom(), keyword()) :: World.t()
  def collection(world, name, facts \\ []) do
    {products, facts} = Keyword.pop(facts, :products, [])
    {rules, facts} = Keyword.pop(facts, :rules, [])

    given =
      %{
        name: words(world, name).name,
        kind: if(rules == [], do: :hand, else: :rule),
        product_ids: Enum.map(products, &thing(world, &1).id),
        rules: rules(rules)
      }
      |> Map.merge(Map.new(facts))

    thing(world, name, create!(world, Collection, given))
  end

  @doc ~S|Conditions as a form sends them: `rules([{"price", "under", 3000}])`.|
  @spec rules([{String.t(), String.t(), term()}]) :: [map()]
  def rules(rules),
    do: for({field, op, value} <- rules, do: %{"field" => field, "op" => op, "value" => value})

  @doc "The products in a collection now, in its order, by the names the test keeps them under."
  @spec contents(World.t(), atom()) :: [atom()]
  def contents(world, name) do
    names = for {name, %Product{id: id}} <- world.things, into: %{}, do: {id, name}
    collection = Ash.get!(Collection, thing(world, name).id, as_system(world))
    collection |> Collections.query() |> Ash.read!() |> Enum.map(&names[&1.id])
  end

  defp as_system(world), do: [tenant: site_id(world), authorize?: false]

  @doc "The words of a product in the store's main language, its name made for this test alone."
  @spec words(World.t(), atom() | String.t()) :: map()
  def words(world, name) do
    word = name |> to_string() |> String.replace("_", " ") |> String.capitalize()
    %{language: main(world), name: unique(word)}
  end

  @doc "The store's main language."
  @spec main(World.t()) :: String.t()
  def main(world), do: world |> site_id() |> Languages.site() |> hd()

  @doc "The id of a new picture in the store's media library."
  @spec picture(World.t()) :: String.t()
  def picture(world), do: Factory.create_media!(site_id: site_id(world), type: :images).id

  @doc "The variants of a product as they are now, in their order."
  @spec variants(World.t(), atom() | struct()) :: [struct()]
  def variants(world, name) when is_atom(name), do: variants(world, thing(world, name))
  def variants(world, product), do: read(world, product, :variants)

  @doc "The one variant of a product, or the one with these option values."
  @spec variant(World.t(), atom(), map() | nil) :: struct()
  def variant(world, name, values \\ nil)
  def variant(world, name, nil), do: world |> variants(name) |> hd()

  def variant(world, name, values),
    do: world |> variants(name) |> Enum.find(&(&1.option_values == values))

  @doc "A part of a product as it is now: `read(world, :mug, :texts)`."
  @spec read(World.t(), atom() | struct(), atom()) :: term()
  def read(world, name, part) when is_atom(name), do: read(world, thing(world, name), part)

  def read(world, product, part) do
    product
    |> Ash.load!([part], tenant: site_id(world), authorize?: false)
    |> Map.fetch!(part)
  end

  @doc "Saves a product kept under `name` as the current person, for `act/4`."
  @spec save(World.t(), atom(), map()) :: {:ok, struct()} | {:error, term()}
  def save(world, name, facts),
    do: MishkaCommerce.update_product(thing(world, name), facts, as(world))
end
