# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Carts do
  @moduledoc """
  A buyer's verbs for a test that is a pipe (`MishkaCommerce.Test.World`), beside those of `MishkaCommerce.Test.Catalogue`:

      world()
      |> store(:kiln)
      |> live(:mug, price: 2800)
      |> stocked(:mug, 5)
      |> pages_of_the_shop()
      |> browser(:phone)
      |> adds(:mug, 2)
      |> cart()
      #=> %MishkaCommerce.Carts.Shown{units: 2}

  A browser has a session of its own, and is a guest until somebody signs in there (`signs_in_here/2`). Each press goes through
  `MishkaCommerce.Carts`, as those of the blocks do, and what it answered is `world.last`.
  """

  import MishkaCommerce.Test.Catalogue, only: [main: 1, variant: 2, variant: 3]
  import MishkaCommerce.Test.World

  alias MishkaCmsCore.Runtime.VisitorKey
  alias MishkaCommerce.Carts
  alias MishkaCommerce.Carts.{Hooks, Paying, Shown, Who}
  alias MishkaCommerce.Test.{Buyers, Storefront, World}

  @where %{
    "country" => "US",
    "name" => "Mara Lindqvist",
    "line1" => "12 Pottery Lane",
    "city" => "Portland",
    "region" => "OR",
    "postcode" => "97214"
  }

  @doc "The pages, the blocks and the words of the shop are written, and found at their addresses."
  @spec pages_of_the_shop(World.t()) :: World.t()
  def pages_of_the_shop(world), do: world |> Storefront.furnished() |> Storefront.shop_pages()

  @doc "Goes on in the browser `name`, a new one the first time."
  @spec browser(World.t(), atom()) :: World.t()
  def browser(%World{things: things} = world, name) do
    fresh = struct!(VisitorKey, value: :crypto.strong_rand_bytes(32))
    things = things |> Map.put_new({:key, name}, fresh) |> Map.put(:browser, name)
    %{world | things: things}
  end

  @doc "The key of the browser, as the CMS hands it to a page."
  @spec key(World.t()) :: struct()
  def key(world), do: thing(world, {:key, thing(world, :browser)})

  @doc "The person `name`, made the first time, signs in at this browser, and the CMS says so, as at their next request."
  @spec signs_in_here(World.t(), atom()) :: World.t()
  def signs_in_here(world, name) do
    world = Buyers.account(world, name)
    given = %{site_id: site_id(world), user_id: person(world).id, visitor_key: key(world)}
    {:reply, ^given} = Hooks.SignedIn.call(given)
    world
  end

  @doc "Who presses now. `old_page: true` is a page that was opened before the sign-in."
  @spec who(World.t(), keyword()) :: Who.t()
  def who(world, opts \\ []) do
    Who.of(site_id(world), %{
      language: opts[:language] || main(world),
      visitor_key: key(world),
      current_user: if(opts[:old_page], do: nil, else: person(world)),
      client_request: %{remote_ip: opts[:address] || "203.0.113.9"}
    })
  end

  @doc "The cart as its page shows it, `:cart` or `:checkout`."
  @spec cart(World.t(), :cart | :checkout, keyword()) :: Shown.t()
  def cart(world, depth \\ :cart, opts \\ []), do: Carts.shown(who(world, opts), depth: depth)

  @doc "Puts `quantity` of a product in, named as it was kept or as `{name, option values}`."
  @spec adds(World.t(), atom() | tuple(), term(), keyword()) :: World.t()
  def adds(world, product, quantity \\ 1, opts \\ []),
    do: press(world, &Carts.add/3, line(world, product, quantity), opts)

  @doc "Makes the cart hold `quantity` of a product."
  @spec sets(World.t(), atom() | tuple(), term(), keyword()) :: World.t()
  def sets(world, product, quantity, opts \\ []),
    do: press(world, &Carts.set/3, line(world, product, quantity), opts)

  @doc "Writes a code on the cart."
  @spec codes(World.t(), String.t()) :: World.t()
  def codes(world, code), do: press(world, &Carts.code/3, %{"code" => code}, [])

  @doc "Fills in the contact and the address, in Portland unless `more` say another."
  @spec writes(World.t(), map()) :: World.t()
  def writes(world, more \\ %{}) do
    typed = %{"email" => "mara@example.com", "place" => @where}
    place = Map.merge(@where, more["place"] || %{})
    press(world, &Carts.write/3, typed |> Map.merge(more) |> Map.put("place", place), [])
  end

  @doc "Picks a way to be sent, by its name on the page."
  @spec takes(World.t(), String.t()) :: World.t()
  def takes(world, name) do
    %{ways: ways} = cart(world, :checkout)

    way =
      Enum.find(ways, &(name in [&1.name, &1.where])) ||
        ExUnit.Assertions.flunk("#{name} is not one of #{inspect(Enum.map(ways, & &1.name))}")

    press(world, &Carts.deliver/3, %{"delivery" => way.key}, [])
  end

  @doc "Presses to pay, with the sum the page shows now unless `opts[:seen]` is another."
  @spec pays(World.t(), String.t() | nil, keyword()) :: World.t()
  def pays(world, way, opts \\ []) do
    seen = opts[:seen] || cart(world, :checkout).seen
    %{world | last: world |> who(opts) |> Paying.pay(%{"way" => way, "seen" => seen})}
  end

  @doc "What a browser sends for a product."
  @spec line(World.t(), atom() | tuple(), term()) :: map()
  def line(world, product, quantity),
    do: %{"variant_id" => variant_of(world, product).id, "quantity" => to_string(quantity)}

  defp variant_of(world, {name, values}), do: variant(world, name, values)
  defp variant_of(world, name), do: variant(world, name)

  defp press(world, fun, typed, opts), do: %{world | last: fun.(who(world, opts), typed, [])}
end
