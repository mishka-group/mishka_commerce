# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Storefront do
  @moduledoc """
  The shop's verbs for a test that is a pipe (`MishkaCommerce.Test.World`), beside those of `MishkaCommerce.Test.Catalogue`:

      world()
      |> store(:kiln)
      |> live(:mug, price: 2800)
      |> shop_pages()
      |> sees("max=30&sort=price_up")
      #=> [:mug]

  Everything is asked as the current person, a visitor when nobody is.
  """

  import MishkaCommerce.Test.Catalogue, only: [main: 1]
  import MishkaCommerce.Test.World

  require Ash.Query

  alias MishkaCmsCore.Runtime.States.{SiteState, TranslationsState, WebRunTimeMetaDataState}
  alias MishkaCmsCore.Runtime.{Translation, Translations}
  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.{Provision, Test}
  alias MishkaCommerce.Storefront.{Listing, Pages, Thing, Visitor}
  alias MishkaCommerce.Test.World

  @bare %{
    id: "0197",
    product_id: "0197",
    title: "Mug",
    link: "https://shop.example/en/shop/mug",
    currency: "USD",
    there: :sold_out
  }

  @doc "What a feed may be asked to write: a whole product, one with nothing but a name, one with signs in every text."
  @spec things() :: [Thing.t()]
  def things do
    whole = %{
      text: "Holds two cups.",
      picture: "https://shop.example/uploads/mug.jpg",
      price: "28.00",
      sale_price: "21.00",
      sku: "MUG-1",
      barcode: "4006381333931",
      options: %{"Size" => "L"},
      group: "0197",
      there: :in_stock
    }

    signs = %{title: ~s(Mug, "big" & <blue>), text: "line\none\ttwo \u200F]]>", sku: ~s(A"1,2)}
    for more <- [whole, %{}, Map.merge(whole, signs)], do: struct!(Thing, Map.merge(@bare, more))
  end

  @doc "Who looks at the shop now: `language:` and `currency:`, or the shop's own."
  @spec visitor(World.t(), keyword()) :: Visitor.t()
  def visitor(world, opts \\ []) do
    Visitor.of(site_id(world), opts[:language] || main(world),
      currency: opts[:currency],
      actor: person(world)
    )
  end

  @doc "The list at an address, `\"q=mug&sort=price_up\"`, whole."
  @spec listing(World.t(), String.t(), keyword()) :: Listing.t()
  def listing(world, address, opts \\ []),
    do: world |> visitor(opts) |> Listing.read(Plug.Conn.Query.decode(address), opts)

  @doc "The products at an address, in its order, by the names the test keeps them under."
  @spec sees(World.t(), String.t(), keyword()) :: [atom()]
  def sees(world, address, opts \\ []) do
    names = for {name, %Product{id: id}} <- world.things, into: %{}, do: {id, name}
    for item <- listing(world, address, opts).items, do: names[item.id]
  end

  @doc "Writes the pages, the blocks and the words of the shop, as an install does and `store/2` does not."
  @spec furnished(World.t()) :: World.t()
  def furnished(world) do
    {:ok, _report} =
      Provision.ensure!(site_id(world), %{}, actor: Test.actor(store(world), :master))

    world
  end

  @doc "Writes the word `key` of the shop in `language`, as a person does on the CMS page Translations. Commerce brings none but the English."
  @spec translated(World.t(), String.t(), String.t(), String.t()) :: World.t()
  def translated(world, language, key, value) do
    :ok = Translations.register(site_id(world), [key])

    Translation
    |> Ash.Query.for_read(:read_any, %{}, authorize?: false)
    |> Ash.Query.filter(site_id == ^site_id(world) and key == ^key and language == ^language)
    |> Ash.read_one!(authorize?: false)
    |> Ash.Changeset.for_update(:master_update, %{value: value}, authorize?: false)
    |> Ash.update!(authorize?: false)

    _taken_in = :sys.get_state(TranslationsState)
    world
  end

  @doc """
  Puts the pages of the shop where a site's addresses are looked up, as the boot of a host does, with no row and no compiled
  page: enough for an address, until the test ends. `at:` moves one, `%{"commerce:shop" => "/:lang/things"}`.
  """
  @spec shop_pages(World.t(), keyword()) :: World.t()
  def shop_pages(world, opts \\ []) do
    %{site: site} = store(world)
    moved = opts[:at] || %{}

    SiteState.save(Map.take(site, [:id, :name, :host, :priority, :active, :master]))

    for %{extra: %{"record" => record}} = page <- Pages.definitions(site) do
      id = Ash.UUIDv7.generate()
      ExUnit.Callbacks.on_exit({__MODULE__, id}, fn -> WebRunTimeMetaDataState.delete(id) end)

      WebRunTimeMetaDataState.save(%{
        id: id,
        site: site.name,
        path: moved[record] || page.path,
        title: page.title,
        section: "Page",
        priority: 0,
        created_at: DateTime.utc_now(),
        record: record
      })
    end

    world
  end
end
