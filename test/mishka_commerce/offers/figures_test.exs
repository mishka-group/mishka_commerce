# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.FiguresTest do
  @moduledoc "The numbers the pages show about discounts, and what they cost a busy shop."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers
  import MishkaCommerce.Test.Offers

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerce.Offers.{DiscountUse, Figures}
  alias MishkaCommerce.Test

  defp used(world, name, times) do
    %{id: id, site_id: site_id, currency: currency} = thing(world, name)
    today = TimeZones.today(site_id)

    uses =
      for n <- 1..times do
        %{
          site_id: site_id,
          discount_id: id,
          order_id: Ash.UUIDv7.generate(),
          customer_id: thing(world, :mara).id,
          currency: currency,
          amount: Amount.of(currency, 1),
          delivery: Amount.of(currency, 0),
          sales: Amount.of(currency, 9),
          day: Date.add(today, -rem(n, 30))
        }
      end

    Ash.Seed.seed!(DiscountUse, uses, tenant: site_id)
    world
  end

  defp numbers(world), do: world |> person() |> Figures.numbers()
  defp days(world), do: Figures.by_day(thing(world, :spring), actor: person(world))

  test "cost as many queries for 2,000 uses as for a few, and no query answers many rows" do
    world =
      world()
      |> store(:kiln)
      |> person(:owner)
      |> customer(:mara)
      |> discount(:spring)
      |> discount(:autumn)
      |> used(:spring, 3)

    {_few, for_few} = Test.queries(fn -> {numbers(world), days(world)} end)

    busy = world |> used(:spring, 1_000) |> used(:autumn, 1_000)
    {{numbers, days}, for_many} = Test.queries(fn -> {numbers(busy), days(busy)} end)

    assert for_many == for_few
    assert {numbers.uses, numbers.orders} == {2_003, 2_003}
    assert {Amount.plain(numbers.sales), Amount.plain(numbers.given)} == {"18027.00", "2003.00"}
    assert Enum.sum_by(days, &elem(&1, 1)) == 1_003

    {_again, most} = Test.most_rows(fn -> {numbers(busy), days(busy)} end)
    assert most <= 6
  end

  test "of every store are in dollars, and the best is the one that brought the most of them" do
    world =
      world()
      |> store(:kiln)
      |> customer(:mara)
      |> discount(:summer, code: "SUMMER", name: "Summer")
      |> buys(:a, "SUMMER", by: :mara)
      |> store(:matcha)
      |> customer(:mara)
      |> discount(:haru, code: "HARU", name: "Haru")
      |> buys(:b, "HARU", by: :mara, cart: [costs: "1000000"])
      |> assert_ok()

    master = Test.actor(store(world), :master)
    mine = fn numbers -> Enum.map(numbers.best, & &1.discount.name) end

    before = Figures.numbers(master)
    assert "JPY" in before.unrated
    refute "Haru" in mine.(before)

    MishkaCommerce.show_currency!(%{code: "USD", rate: "0.01"},
      tenant: site_id(world),
      authorize?: false
    )

    after_rate = Figures.numbers(master)
    refute "JPY" in after_rate.unrated
    assert ["Haru", "Summer"] = mine.(after_rate)
    [haru, summer] = after_rate.best
    assert Amount.plain(summer.sales) == "50.20"
    assert Amount.compare(haru.sales, summer.sales) == :gt
    assert Amount.same?(after_rate.sales, Money.add!(haru.sales, summer.sales))
  end
end
