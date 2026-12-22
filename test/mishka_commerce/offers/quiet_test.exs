# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.QuietTest do
  # Not async: it listens to every log line of the node.
  use MishkaCommerce.Test.Case, async: false

  import ExUnit.CaptureLog
  import MishkaCommerce.Test.Buyers
  import MishkaCommerce.Test.Offers

  alias MishkaCommerce.{EventLog, Topics}

  @code "HUSHCODE"
  @other "HUSHAGAIN"
  @secrets [@code, @other, "hushcode", "hushagain", "HUSHY-", "Quiet Mara"]
  @counted for name <- [
                 :taken,
                 :given_back,
                 :refused,
                 :wrong_code,
                 :slowed_down,
                 :many_tries,
                 :codes
               ],
               do: [:mishka_cms, :commerce_offers, name]

  # Everything a store and a checkout do with a code, the refused ones too.
  defp life(world) do
    facts = %{name: "Ten", percent: 10, code: @code, once_per_customer: true}

    world =
      world
      |> customer(:mara, name: "Quiet Mara")
      |> act("makes one", &MishkaCommerce.create_discount(facts, as(&1)), keep: :ten)
      |> act("makes it twice", &MishkaCommerce.create_discount(facts, as(&1)))
      |> act("duplicates", &MishkaCommerce.duplicate_discount(thing(&1, :ten).id, as(&1)),
        keep: :copy
      )
      |> act(
        "types a code on the copy",
        &MishkaCommerce.update_discount(thing(&1, :copy), %{new_code: @other}, as(&1))
      )
      |> act(
        "makes many",
        &MishkaCommerce.make_discount_codes(thing(&1, :ten), 5, %{prefix: "HUSHY"}, as(&1))
      )

    [one | _] = MishkaCommerce.discount_codes!(thing(world, :ten).id, as(world))
    priced = price(world, @code, by: :mara)
    me = "visitor-#{System.unique_integer()}"

    world = world |> buys(:a, @code, by: :mara) |> assert_ok()
    {:refuse, _used_before} = order(priced, thing(world, :mara), cart(world))
    for n <- 1..200, do: price(world, "#{@code}#{n}", visitor: me)

    world
    |> answer("commerce:discount:before_apply", fn _payload -> raise one.code end)
    |> tap(&price(&1, one.code))
    |> cancels(:a)
    |> assert_ok()
  end

  defp quiet!(text, where) do
    for secret <- @secrets,
        do: refute(text =~ secret, "#{where} says #{inspect(secret)}")
  end

  defp whole(term),
    do: inspect(term, limit: :infinity, printable_limit: :infinity, structs: false)

  test "no log line, telemetry, broadcast, event or error has a code or a buyer" do
    world = world() |> store(:kiln) |> person(:owner)
    id = site_id(world)
    test = self()

    :telemetry.attach_many(
      "quiet-offers",
      @counted,
      fn name, counts, about, _config -> send(test, {:counted, name, counts, about}) end,
      nil
    )

    on_exit(fn -> :telemetry.detach("quiet-offers") end)

    for moment <- ["created", "updated"],
        do: MishkaCommerce.TestEndpoint.subscribe("commerce:discount:#{id}:#{moment}")

    Topics.subscribe("discounts", id)
    level = Logger.level()
    Logger.configure(level: :info)
    on_exit(fn -> Logger.configure(level: level) end)

    {world, log} = with_log(fn -> life(world) end)
    quiet!(log, "the log")

    counted = heard_all(:counted)
    assert counted |> Enum.map(&elem(&1, 1)) |> Enum.uniq() |> Enum.sort() == Enum.sort(@counted)
    quiet!(whole(counted), "telemetry")

    told = heard_all(:told)
    assert Enum.any?(told, &match?(%Phoenix.Socket.Broadcast{}, &1))
    quiet!(whole(told), "a broadcast")

    quiet!(whole(Ash.read!(EventLog, authorize?: false)), "the event log")
    quiet!(Enum.join(world.steps), "an error a person reads")
  end

  defp heard_all(kind) do
    receive do
      {:counted, _name, _counts, _about} = heard when kind == :counted ->
        [heard | heard_all(kind)]

      %Phoenix.Socket.Broadcast{} = heard when kind == :told ->
        [heard | heard_all(kind)]

      {:commerce, _area, _moment, _about} = heard when kind == :told ->
        [heard | heard_all(kind)]
    after
      0 -> []
    end
  end
end
