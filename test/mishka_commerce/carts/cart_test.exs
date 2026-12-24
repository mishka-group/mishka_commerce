# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.CartTest do
  @moduledoc "What a buyer does with a cart, through the door every block and endpoint asks (`MishkaCommerce.Carts`)."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Carts, Catalogue}
  import MishkaCommerce.Test.Stock, except: [shop: 1]
  import MishkaCommerce.Test.Offers, only: [discount: 3]

  alias MishkaCommerce.Carts
  alias MishkaCommerce.Carts.{Cart, CartLine, Limits, Who}

  defp shop(facts \\ []) do
    world()
    |> store(:plain, facts)
    |> live(:mug, price: "28.00")
    |> live(:bowl, price: "12.50")
    |> stocked(:mug, 5)
    |> stocked(:bowl, 40)
    |> pages_of_the_shop()
    |> browser(:phone)
  end

  defp held(world, %{lines: lines}) do
    names = for name <- [:mug, :bowl], into: %{}, do: {variant(world, name).id, name}
    Map.new(lines, &{names[&1.id], &1.quantity})
  end

  defp rows(world), do: Ash.read!(Cart, tenant: site_id(world), authorize?: false)

  test "a product is put in, twice is two, and the line says what it costs" do
    world = shop() |> adds(:mug) |> adds(:mug)
    assert %{said: "In your cart", tone: :good, units: 2, paused: nil} = world.last

    assert %{lines: [line], total: "$56.00", trouble: nil} = cart(world)
    assert %{quantity: 2, each: "$28.00", total: "$56.00", trouble: nil} = line
    assert line.name =~ "Mug"
  end

  test "units are changed and a line is taken out, and taking out the last leaves an empty cart" do
    world = shop() |> adds(:mug, 2) |> adds(:bowl) |> sets(:mug, 1)
    assert %{total: "$40.50", units: 2} = world.last

    world = sets(world, :mug, 0)
    assert %{total: "$12.50"} = world.last
    assert held(world, world.last) == %{bowl: 1}
    assert %{empty: true, lines: [], units: 0} = sets(world, :bowl, 0).last
  end

  test "a number as people write it is read, and what is none changes nothing" do
    world = shop() |> adds(:bowl) |> sets(:bowl, "٣")
    assert world.last.units == 3
    assert sets(world, :bowl, "a few").last.units == 3
    assert sets(world, :bowl, "-4").last.units == 3
  end

  test "each browser has its own cart, each account too, and each store" do
    world = shop() |> adds(:mug) |> browser(:laptop)
    assert cart(world).empty
    assert %{units: 1} = world |> adds(:bowl) |> cart()
    assert held(world, world |> browser(:phone) |> cart()) == %{mug: 1}

    other = world |> store(:other) |> pages_of_the_shop() |> browser(:phone)
    assert cart(other).empty
    assert Carts.add(who(other), line(world, :mug, 1)).said == "This is not sold right now."
    assert rows(other) |> Enum.all?(&(&1.site_id == site_id(other)))
  end

  test "what a browser sends of a price, a total, a currency or whose cart it is changes nothing" do
    world = shop() |> adds(:mug)
    [%{id: id}] = rows(world)

    typed =
      Map.merge(line(world, :bowl, 1), %{
        "price" => "0.01",
        "unit" => "0.01",
        "total" => "0",
        "currency" => "IRR",
        "cart_id" => id,
        "user_id" => Ash.UUIDv7.generate(),
        "customer_id" => Ash.UUIDv7.generate()
      })

    stranger = browser(world, :another)
    assert %{total: "$12.50", units: 1} = Carts.add(who(stranger), typed)
    assert %{total: "$28.00", units: 1} = world |> browser(:phone) |> cart()
  end

  test "too many for the shelf and too many for an order are said, and nothing tells how many are left" do
    world = shop() |> adds(:mug, 9)
    assert %{tone: :bad, said: said} = world.last
    refute said =~ ~r/\d/

    world = world |> adds(:mug, 5) |> adds(:mug)
    assert %{tone: :bad, units: 5} = world.last
    assert sets(world, :bowl, 1).last.units == 5
    assert adds(world, :bowl, Limits.units() + 1).last.tone == :bad
  end

  test "a changed price and a thing that is gone are said at the line" do
    world = shop() |> adds(:mug) |> adds(:bowl)
    id = variant(world, :mug).id

    Ash.Seed.update!(variant(world, :mug), %{price: money_of(world, "30.00")},
      tenant: site_id(world)
    )

    assert %{lines: [%{id: ^id, told: told, total: "$30.00", trouble: nil}, _bowl]} = cart(world)
    assert told =~ "$28.00" and told =~ "$30.00"

    Ash.Seed.update!(thing(world, :mug), %{status: :draft}, tenant: site_id(world))
    assert %{lines: [gone, _bowl], total: "$12.50", trouble: "" <> _} = cart(world)
    assert %{id: ^id, total: nil, trouble: "" <> _} = gone
  end

  test "a code counts, says why it does not, and is taken out" do
    world = shop() |> discount(:tenth, percent: 10) |> adds(:mug)
    code = thing(world, :tenth).code

    assert %{code: ^code, total: "$25.20", tone: :good} = codes(world, code).last
    assert %{code: nil, total: "$28.00"} = codes(world, "").last
    assert %{code: nil, tone: :bad, said: "" <> _} = codes(world, "NOBODYHASIT").last
  end

  test "presses have a limit for one visitor, and another one's are not counted with them" do
    world = shop()
    for _press <- 1..60, do: sets(world, :mug, 1)
    assert %{tone: :bad, said: "That was a lot at once." <> _} = adds(world, :mug).last
    assert adds(browser(world, :another), :mug).last.tone == :good
  end

  test "two presses at the same moment both count, in one cart" do
    world = shop()

    [1, 2]
    |> Task.async_stream(fn _press -> adds(world, :bowl) end)
    |> Stream.run()

    assert %{units: 2} = cart(world)
    assert [_one] = rows(world)
  end

  test "the queries of a cart and of a checkout do not grow with the lines" do
    world = shop() |> adds(:mug)
    {_shown, few} = MishkaCommerce.Test.queries(fn -> cart(world) end)
    {_shown, few_to_pay} = MishkaCommerce.Test.queries(fn -> cart(world, :checkout) end)

    world =
      for number <- 1..12, reduce: world do
        world ->
          name = :"thing#{number}"

          world
          |> live(name, price: "3")
          |> stocked(name, 9)
          |> adds(name)
      end

    {%{lines: lines}, many} = MishkaCommerce.Test.queries(fn -> cart(world) end)
    assert length(lines) == 13
    assert many == few
    assert many <= 22

    {_shown, to_pay} = MishkaCommerce.Test.queries(fn -> cart(world, :checkout) end)
    assert to_pay == few_to_pay
    assert to_pay <= 39
  end

  describe "signing in" do
    test "a guest's cart is the account's from then on, once, and the browser's old page writes nothing" do
      world = shop() |> adds(:mug, 2) |> signs_in_here(:mara)
      assert %{units: 2} = cart(world)

      world = signs_in_here(world, :mara)
      assert %{units: 2} = cart(world)

      late = adds(world, :bowl, 1, old_page: true)
      assert %{tone: :bad, said: "This page is an old one. Load it again."} = late.last
      assert %{units: 2} = cart(world)
    end

    test "the account's own cart gets the lines, the greater number of what both have" do
      world =
        shop()
        |> signs_in_here(:mara)
        |> adds(:mug, 1)
        |> adds(:bowl, 3)
        |> browser(:laptop)
        |> person(:visitor)
        |> adds(:mug, 2)
        |> signs_in_here(:mara)

      assert held(world, cart(world)) == %{mug: 2, bowl: 3}
      assert Enum.count(rows(world), &(&1.state == :open)) == 1
    end

    test "nobody else at that browser sees it" do
      world = shop() |> adds(:mug) |> signs_in_here(:mara) |> person(:visitor)
      assert cart(browser(world, :fresh)).empty
    end
  end

  test "a cart nobody came back to is forgotten with its lines, and one of yesterday stays" do
    world = shop() |> adds(:mug) |> browser(:laptop) |> adds(:bowl)
    [old, _new] = Enum.sort_by(rows(world), & &1.id)
    long_ago = DateTime.add(DateTime.utc_now(), -200, :day)
    Ash.Seed.update!(old, %{updated_at: long_ago}, tenant: site_id(world))

    AshOban.Test.schedule_and_run_triggers({Cart, :forget}, drain_queues?: true)
    assert [%{id: kept}] = rows(world)
    refute kept == old.id
    assert [%{cart_id: ^kept}] = Ash.read!(CartLine, tenant: site_id(world), authorize?: false)
  end

  test "with no session and nobody signed in there is no cart to press" do
    world = shop()
    assert Who.of(site_id(world), %{language: "en"}) == nil
    assert Carts.shown(nil) == nil
  end
end
