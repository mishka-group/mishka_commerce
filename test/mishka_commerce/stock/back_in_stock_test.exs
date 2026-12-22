# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.BackInStockTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Stock

  alias MishkaCommerce.Events
  alias MishkaCommerce.Stock.BackInStockRequest

  @back Events.stock_back_for_buyer()
  @confirm Events.stock_confirm_buyer()

  defp shop do
    world()
    |> store(:kiln)
    |> live(:pot, sold_out_way: :tell_me)
    |> live(:jug, sold_out_way: :tell_me)
    |> live(:cup, sold_out_way: :tell_me)
    |> live(:bowl, sold_out_way: :tell_me)
    |> live(:mug)
    |> person(:visitor)
  end

  defp asks(world, product, email, opts \\ []) do
    facts = %{consent: Keyword.get(opts, :consent, true)}
    visitor = %{commerce_visitor: Keyword.get(opts, :visitor, email)}

    act(world, "asks for #{email}", fn world ->
      id = variant(world, product).id
      MishkaCommerce.tell_me_when_back(id, email, facts, [{:context, visitor} | as(world)])
    end)
  end

  defp request(world, product, email) do
    id = variant(world, product).id
    Enum.find(requests(world), &(to_string(&1.email) == email and &1.variant_id == id))
  end

  defp requests(world),
    do: Ash.read!(BackInStockRequest, tenant: site_id(world), authorize?: false)

  defp confirms(world, product, email) do
    %{key: key} = request(world, product, email)
    act(world, "confirms", &MishkaCommerce.confirm_telling_me(key, as(&1)))
  end

  defp stops(world, product, email) do
    %{key: key} = request(world, product, email)
    act(world, "stops", &MishkaCommerce.stop_telling_me(key, as(&1)))
  end

  defp clock(world), do: act(world, "the clock", &run_jobs/1)
  defp told(world, event), do: for(%{kind: :told, event: ^event} = told <- world.news, do: told)

  defp long_ago(world) do
    for request <- requests(world), request.asked_at do
      Ash.Seed.update!(request, %{asked_at: DateTime.add(request.asked_at, -2, :day)})
    end

    world
  end

  test "an owner who confirms is told once, whatever comes in after, and is counted for the seller" do
    world =
      shop()
      |> asks(:pot, "ana@example.com", consent: false)
      |> assert_refused("Say yes to one email")
      |> asks(:pot, "ana@example.com")
      |> assert_ok()
      |> assert_told(@confirm)
      |> assert_stock(:pot, waiting: 0)
      |> confirms(:pot, "ana@example.com")
      |> assert_ok()
      |> assert_stock(:pot, waiting: 1)

    assert %{state: :waiting, consented_at: %DateTime{}} =
             request(world, :pot, "ana@example.com")

    world = world |> stocked(:pot, 3) |> clock() |> assert_told(@back)
    refute inspect(world.news) =~ "ana@example.com"
    world |> clock() |> refute_told(@back)
  end

  test "only of what is sold out and offers it" do
    shop()
    |> stocked(:pot, 1)
    |> asks(:pot, "ana@example.com")
    |> assert_refused("is not sold out")
    |> asks(:mug, "ana@example.com")
    |> assert_refused("is not sold out")
    |> asks(:jug, "no address")
    |> assert_refused()
  end

  test "a signed-in buyer's own confirmed address needs no email; another's, or one not confirmed, does" do
    world = shop() |> person(:ana, :nobody)
    ana = person(world)
    world = asks(world, :pot, to_string(ana.email))
    assert %{state: :asked} = request(world, :pot, to_string(ana.email))

    confirmed = %{ana | confirmed_at: DateTime.utc_now()}

    ask = fn world, email ->
      act(world, "asks signed in", fn world ->
        MishkaCommerce.tell_me_when_back(variant(world, :pot).id, email, %{consent: true},
          tenant: site_id(world),
          actor: confirmed
        )
      end)
    end

    world = world |> ask.(to_string(ana.email)) |> refute_told(@confirm)
    assert %{state: :waiting} = request(world, :pot, to_string(ana.email))

    world = ask.(world, "ben@example.com")
    assert %{state: :asked, consented_at: nil} = request(world, :pot, "ben@example.com")
  end

  describe "a stranger who types another person's address" do
    test "consents to nothing in their name" do
      world = shop() |> asks(:pot, "ana@example.com", visitor: "stranger")
      assert %{state: :asked, consented_at: nil} = request(world, :pot, "ana@example.com")
      world |> stocked(:pot, 3) |> clock() |> refute_told(@back)
    end

    test "breaks no link, moves no date and arms nothing again" do
      world = shop() |> asks(:pot, "ana@example.com") |> confirms(:pot, "ana@example.com")
      before = request(world, :pot, "ana@example.com")

      world =
        world
        |> long_ago()
        |> asks(:pot, "ANA@example.com", visitor: "stranger")
        |> refute_told(@confirm)

      after_it = request(world, :pot, "ana@example.com")
      fields = [:key, :state, :consented_at, :decided_at, :language]
      assert Map.take(after_it, fields) == Map.take(before, fields)

      world = world |> stocked(:pot, 1) |> clock() |> assert_told(@back)
      hold(world, :cem, pot: 1)

      world = asks(world, :pot, "ana@example.com", visitor: "stranger")
      assert %{state: :told, key: key} = request(world, :pot, "ana@example.com")
      assert key == before.key

      world |> stocked(:pot, 1) |> clock() |> refute_told(@back)
    end

    test "gets nobody written to who said stop, for any product, until they say otherwise" do
      world =
        shop()
        |> asks(:pot, "ana@example.com")
        |> confirms(:pot, "ana@example.com")
        |> stops(:pot, "ana@example.com")
        |> long_ago()
        |> asks(:pot, "ana@example.com", visitor: "stranger")
        |> assert_ok()
        |> refute_told(@confirm)
        |> asks(:jug, "ana@example.com", visitor: "stranger")
        |> assert_ok()
        |> refute_told(@confirm)

      assert %{state: :stopped} = request(world, :pot, "ana@example.com")
      world |> stocked(:pot, 1) |> clock() |> refute_told(@back)

      world
      |> confirms(:pot, "ana@example.com")
      |> asks(:cup, "ana@example.com")
      |> assert_told(@confirm)
    end

    test "fills no mailbox: one email a variant and three an address in a day, with the same answer" do
      world =
        Enum.reduce([:pot, :pot, :jug, :cup, :bowl, :bowl], shop(), fn product, world ->
          world |> asks(product, "ana@example.com", visitor: product) |> assert_ok()
        end)

      sent = for request <- requests(world), request.asked_at, do: request.variant_id
      assert length(sent) == 3
      world |> long_ago() |> asks(:bowl, "ana@example.com") |> assert_told(@confirm)
    end

    test "is answered the same for an address that is known, stopped and new" do
      world = shop() |> asks(:pot, "ana@example.com") |> stops(:pot, "ana@example.com")

      answers =
        for email <- ["ana@example.com", "new@example.com"] do
          asks(world, :pot, email, visitor: "stranger").last
        end

      assert answers == [:ok, :ok]

      for call <- [&MishkaCommerce.confirm_telling_me/2, &MishkaCommerce.stop_telling_me/2],
          do: assert(call.("nobody's key", as(world)) == :ok)
    end

    test "asks ten times an hour, whatever the addresses" do
      world =
        Enum.reduce(1..10, shop(), fn number, world ->
          world |> asks(:pot, "buyer#{number}@example.com", visitor: "stranger") |> assert_ok()
        end)

      world
      |> asks(:pot, "buyer11@example.com", visitor: "stranger")
      |> assert_refused("too often")
      |> asks(:pot, "buyer11@example.com", visitor: "somebody else")
      |> assert_ok()
    end

    test "reads no request, and no page's news carries an address" do
      world =
        shop()
        |> asks(:pot, "ana@example.com")
        |> confirms(:pot, "ana@example.com")
        |> assert_announced("stock", :changed)

      assert Ash.read(BackInStockRequest, as(world)) == {:ok, []}
      refute inspect(world.news) =~ "ana@example.com"
    end
  end

  test "what was told, and what nobody confirmed, is deleted in time; a stop is kept" do
    world =
      shop()
      |> asks(:pot, "ana@example.com")
      |> asks(:pot, "ben@example.com")
      |> asks(:pot, "cem@example.com")
      |> stops(:pot, "cem@example.com")

    old = DateTime.add(DateTime.utc_now(), -31, :day)
    Ash.Seed.update!(request(world, :pot, "ana@example.com"), %{state: :told, told_at: old})
    Ash.Seed.update!(request(world, :pot, "ben@example.com"), %{asked_at: old})

    AshOban.Test.schedule_and_run_triggers({BackInStockRequest, :forget})
    assert [%{state: :stopped}] = requests(world)
  end
end
