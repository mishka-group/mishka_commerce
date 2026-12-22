# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.QuietTest do
  # Not async: it listens to every log line of the node.
  use MishkaCommerce.Test.Case, async: false

  import ExUnit.CaptureLog
  import MishkaCommerce.Test.Buyers

  alias MishkaCommerce.{Buyers, EventLog, Topics}
  alias MishkaCommerce.Buyers.{Customer, CustomerEvent}

  @secrets ["Quiet Mara", "quiet.mara", "+44 7000 123", "77 Hidden Lane", "Hushville", "hush tag"]
  @counted for name <- [:entered, :claimed, :credit, :consent, :merged],
               do: [:mishka_cms, :commerce_buyers, name]

  # Everything a store does with a customer, the refused ones too.
  defp life(world) do
    n = System.unique_integer([:positive])
    typed = %{email: "quiet.mara#{n}@example.com", name: "Quiet Mara", phone: "+44 7000 123"}

    {:ok, mara} = Buyers.enter(typed, site_id(world))
    home = %{line1: "77 Hidden Lane", city: "Hushville", country: "GB"}

    world
    |> thing(:mara, mara)
    |> address(:mara, home)
    |> agrees(:mara)
    |> credit(:mara, 1800)
    |> customer(:twin, name: "Quiet Mara")
    |> act("tags", &MishkaCommerce.tag_customer(thing(&1, :mara), "hush tag", as(&1)))
    |> act("notes", &MishkaCommerce.note_customer(mara.id, "Quiet Mara, 77 Hidden Lane", as(&1)))
    |> act("adds twice", &MishkaCommerce.create_customer(typed, as(&1)))
    |> act(
      "a bad email",
      &MishkaCommerce.create_customer(%{typed | email: "quiet.mara@"}, as(&1))
    )
    |> act("a stale save", fn world ->
      MishkaCommerce.update_customer(mara, %{phone: "+44 7000 123 1"}, as(world))
      MishkaCommerce.update_customer(mara, %{phone: "+44 7000 123 2"}, as(world))
    end)
    |> account(:me, email: :mara)
    |> act("claims", &Buyers.open_account(person(&1), site_id(&1)))
    |> person(:owner)
    |> refresh(:mara)
    |> act(
      "merges",
      &MishkaCommerce.merge_customer(thing(&1, :mara), thing(&1, :twin).id, as(&1))
    )
    |> assert_ok()
  end

  defp quiet!(text, where) do
    for secret <- @secrets,
        do: refute(text =~ secret, "#{where} says #{inspect(secret)}")
  end

  defp whole(term),
    do: inspect(term, limit: :infinity, printable_limit: :infinity, structs: false)

  test "no log line, telemetry, broadcast, event log, history or error has a word of whose it is" do
    world = world() |> store(:kiln) |> person(:owner)
    id = site_id(world)
    test = self()

    :telemetry.attach_many(
      "quiet",
      @counted,
      fn name, counts, about, _config -> send(test, {:counted, name, counts, about}) end,
      nil
    )

    on_exit(fn -> :telemetry.detach("quiet") end)

    for topic <- ["commerce:customer:created", "commerce:customer:updated"],
        do: MishkaCommerce.TestEndpoint.subscribe("#{topic}")

    for moment <- ["created", "updated"],
        do: MishkaCommerce.TestEndpoint.subscribe("commerce:customer:#{id}:#{moment}")

    Topics.subscribe("customers", id)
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

    # The history says which tag, the store's own word, and nothing else that somebody typed.
    quiet!(rows(CustomerEvent, id) |> whole() |> String.replace("hush tag", ""), "the history")
    quiet!(world.steps |> Enum.join(), "an error a person reads")

    quiet!(
      inspect(Ash.get!(Customer, thing(world, :mara).id, tenant: id, authorize?: false)),
      "inspect"
    )
  end

  # The metadata of Ash is of the notification of the row, and holds its ids alone.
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

  defp rows(resource, id), do: Ash.read!(resource, tenant: id, authorize?: false)
end
