# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.SecretsTest do
  @moduledoc "A planted key is looked for everywhere a key could end up."

  use MishkaCommerce.Test.Case, async: true

  import ExUnit.CaptureLog
  import MishkaCommerce.Test.Pay

  alias MishkaCommerce.Pay.Connection
  alias MishkaCommerce.Repo

  defp planted(world) do
    for set <- [:test, :live], name <- ["secret_key", "webhook_secret"], do: key(world, set, name)
  end

  defp rows(table, world) do
    %{rows: rows} =
      Repo.query!("SELECT row_to_json(t)::text FROM #{table} t WHERE site_id = $1", [
        Ecto.UUID.dump!(site_id(world))
      ])

    Enum.map_join(rows, "\n", &hd/1)
  end

  defp nowhere(text, world), do: for(key <- planted(world), do: refute(text =~ key))

  test "it is sealed in its row, and in no row of the event log" do
    world = world() |> store(:kiln) |> connected() |> person(:owner)

    MishkaCommerce.save_provider_keys!(
      connection(world),
      %{test_keys: made_up("stripe", :test)},
      as(world)
    )

    for table <- ["mishka_commerce_pay_connections", "mishka_commerce_event_logs"] do
      kept = rows(table, world)
      assert kept != ""
      nowhere(kept, world)
      refute kept =~ "sk_test_"
      refute kept =~ "sk_live_"
      refute kept =~ "whsec_"
    end
  end

  test "it is in no inspect, no log and no telemetry of a sale, a refusal or a message" do
    MishkaCommerce.Test.watch_telemetry([
      [:mishka_cms, :commerce_pay, :checkout, :stop],
      [:mishka_cms, :commerce_pay, :refund, :stop]
    ])

    world =
      world()
      |> store(:kiln)
      |> connected()
      |> bank()
      |> person(:owner)
      |> switch("provider_tax", false)

    said =
      capture_log(fn ->
        send(self(), {:row, inspect(connection(world), structs: true, limit: :infinity)})

        assert {:error, error} =
                 MishkaCommerce.connect_provider(
                   %{
                     provider: "stripe",
                     test_keys: %{"secret_key" => key(world, :live, "secret_key")}
                   },
                   as(world)
                 )

        send(self(), {:row, inspect(error, limit: :infinity) <> Exception.message(error)})
        message(world, "payment_intent.succeeded", "pi_1", secret: "whsec_other")

        MishkaPay.Test.stub_http(
          &Plug.Conn.send_resp(&1, 401, "no: #{key(world, :test, "secret_key")}")
        )

        assert {:error, sentence} =
                 MishkaCommerce.Pay.checkout(site_id(world), %{
                   way: "stripe:card",
                   tax: nil,
                   cart_id: Ecto.UUID.generate(),
                   cart_version: "v1",
                   snapshot: bought(100),
                   attempt: 1,
                   total: MishkaCommerce.Money.new(100, "USD") |> elem(1),
                   success_url: "https://shop.test/a",
                   cancel_url: "https://shop.test/b"
                 })

        send(self(), {:row, sentence})
      end)

    nowhere(said, world)
    assert_received {:telemetry, _event, _times, told}
    nowhere(inspect(told, limit: :infinity), world)

    for _each <- 1..3 do
      assert_received {:row, row}
      nowhere(row, world)
    end
  end

  test "no page, export or API reads it: the attributes are sensitive and private" do
    for name <- [:test_keys, :live_keys] do
      attribute = Ash.Resource.Info.attribute(Connection, name)
      assert attribute.sensitive?
      refute attribute.public?
    end

    for action <- Ash.Resource.Info.actions(Connection),
        argument <- action.arguments,
        argument.name in [:test_keys, :live_keys],
        do: assert(argument.sensitive?)
  end
end
