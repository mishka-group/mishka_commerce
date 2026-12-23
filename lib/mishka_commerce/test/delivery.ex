# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Delivery do
  @moduledoc """
  The delivery's verbs for a test that is a pipe (`MishkaCommerce.Test.World`):

      import MishkaCommerce.Test.Delivery

      world()
      |> store(:kiln)
      |> zone(:home, ["US"])
      |> rate(:post, :home, price_minor: 600, free_from_minor: 8_000)
      |> offers(country: "US", subtotal_minor: 4_800)
      #=> %MishkaCommerce.Delivery.Answer{offers: [%{name: "Post", price_minor: 600}]}

  `courier/2`, `own_rate/4` and `measured/2` put a courier, a rate and a map of a plugin in that do what a function says, for this
  store alone.

  A store of the kit is at home in the country of its profile (`home/1`). `offers/3` asks the one call everybody asks
  (`MishkaCommerce.Delivery.offers/2`) for a cart of one item of 500 g and 48.00.
  """

  import MishkaCommerce.Test.Factory
  import MishkaCommerce.Test.World

  alias MishkaCommerce.Delivery
  alias MishkaCommerce.Delivery.{Answer, Box, LocalDelivery, PickupPoint}
  alias MishkaCommerce.Delivery.{ShippingRate, ShippingZone}
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.{Desk, World}
  alias MishkaCommerce.Test.Kinds.{AnyCourier, AnyMap, AnyRate}

  @cart %{items: 1, subtotal_minor: 4_800, weight_grams: 500}

  @doc "A zone of the current store, kept under `name`."
  @spec zone(World.t(), atom(), [String.t()]) :: World.t()
  def zone(world, name, countries),
    do: made(world, name, ShippingZone, %{countries: countries})

  @doc "A rate of the zone kept under `zone`, kept under `name`: 6.00 in 3 to 5 days, unless the facts say another."
  @spec rate(World.t(), atom(), atom(), keyword()) :: World.t()
  def rate(world, name, zone, facts \\ []) do
    known = %{zone_id: thing(world, zone).id, takes: "3 to 5 days", price_minor: 600}
    made(world, name, ShippingRate, Map.merge(known, Map.new(facts)))
  end

  @doc "A pickup place of the current store, kept under `name`."
  @spec pickup(World.t(), atom(), keyword()) :: World.t()
  def pickup(world, name, facts \\ []) do
    known = %{address: "1420 SE Alder Street", hours: "Every day, 10:00 to 18:00"}
    made(world, name, PickupPoint, Map.merge(known, Map.new(facts)))
  end

  @doc "The store's own delivery, kept under `:local`: to the postcode 97214 for 5.00, unless the facts say another."
  @spec near(World.t(), keyword()) :: World.t()
  def near(world, facts \\ []) do
    known = %{by: :postcode, postcodes: ["97214"], price_minor: 500}
    thing(world, :local, create!(world, LocalDelivery, Map.merge(known, Map.new(facts))))
  end

  @doc "A box of the current store, kept under `name`."
  @spec box(World.t(), atom(), pos_integer()) :: World.t()
  def box(world, name, grams),
    do: made(world, name, Box, %{size: "20 × 15 × 10 cm", weight_grams: grams})

  defp made(world, name, resource, facts) do
    word = name |> to_string() |> String.replace("_", " ") |> String.capitalize()
    thing(world, name, create!(world, resource, Map.put_new(facts, :name, word)))
  end

  @doc "A courier of the store that answers what `fun` says of a request, and is asked for each cart."
  @spec courier(World.t(), (Delivery.Request.t() -> term())) :: World.t()
  def courier(world, fun) do
    stand_in(world, AnyCourier, fun)
    setting(world, Delivery.key(:live_prices), true)
  end

  @doc "A rate of a plugin, whose price is what `fun` says of a request, in the zone kept under `zone`."
  @spec own_rate(World.t(), atom(), atom(), (Delivery.Request.t() -> term())) :: World.t()
  def own_rate(world, name, zone, fun) do
    stand_in(world, AnyRate, fun)
    rate(world, name, zone, kind: AnyRate.__contract_values__().key)
  end

  @doc "What says how far a buyer of the store is: `fun` is given the request, and answers as `MishkaCommerce.Plugin.Distance` does."
  @spec measured(World.t(), (Delivery.Request.t() -> term())) :: World.t()
  def measured(world, fun), do: stand_in(world, AnyMap, fun)

  defp stand_in(world, plugin, fun) do
    {id, event} = {site_id(world), plugin.config(:__event__)}
    :ok = Test.plug_in(store(world), plugin)
    :ok = Desk.keep(id, event, fun)
    ExUnit.Callbacks.on_exit({plugin, id}, fn -> Desk.forget(id, event) end)
    world
  end

  @doc "The country the current store is at home in."
  @spec home(World.t()) :: String.t()
  def home(world), do: profile(world).home_country

  @doc "What a cart may choose. `facts` are the request's, over a cart of one item; `opts` are the call's."
  @spec offers(World.t(), keyword(), keyword()) :: Answer.t()
  def offers(world, facts \\ [], opts \\ []) do
    {:ok, answer} = world |> facts(facts) |> Delivery.offers(opts)
    answer
  end

  @doc "The facts `offers/3` asks with, for `MishkaCommerce.Delivery.choose/3`."
  @spec facts(World.t(), keyword()) :: map()
  def facts(world, facts \\ []) do
    facts = Map.new(facts)
    cart = if Map.has_key?(facts, :lines), do: %{}, else: @cart
    cart |> Map.merge(facts) |> Map.put(:site_id, site_id(world))
  end

  @doc "The names and the prices of the offers of an answer, in their order."
  @spec prices(Answer.t()) :: [{String.t(), non_neg_integer()}]
  def prices(%Answer{offers: offers}), do: Enum.map(offers, &{&1.name, &1.price_minor})
end
