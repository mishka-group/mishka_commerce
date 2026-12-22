# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.WebhookControllerTest do
  use MishkaCommerce.ConnCase, async: false

  import Plug.Conn, only: [put_req_header: 3]

  alias MishkaCommerce.Pay.{InboxEvent, Tenant}
  alias MishkaCommerce.Test.{Factory, Pay}
  alias MishkaCommerceWeb.WebhookController

  @moduletag :store

  setup %{store: store} do
    keys = Pay.made_up("stripe", :test)

    Factory.create!(store, MishkaCommerce.Pay.Connection, %{provider: "stripe", test_keys: keys})
    %{keys: keys, tenant: Tenant.name(store.site.id, :test)}
  end

  defp at_store, do: MishkaCmsCore.Test.Admin.build_conn_for_host()

  defp send_to(address, body, headers) do
    headers
    |> Enum.reduce(at_store(), fn {name, value}, conn -> put_req_header(conn, name, value) end)
    |> post(address, body)
  end

  test "a signed message comes in through the CMS's own parsers, with no sign-in",
       %{keys: keys, tenant: tenant} do
    object = MishkaPay.Test.stripe_object(:payment_intent, %{"id" => "pi_1"})

    {body, headers} =
      MishkaPay.Test.signed_event("payment_intent.succeeded", object, keys["webhook_secret"],
        id: "evt_route"
      )

    address = WebhookController.address("", "stripe", tenant)
    assert address == "/webhooks/commerce/stripe/#{tenant}"
    conn = send_to(address, body, headers)

    assert response(conn, 200) == ""
    assert [%{event_id: "evt_route"}] = Ash.read!(InboxEvent, authorize?: false)
  end

  test "a body over the limit is refused after the parsers read it", %{tenant: tenant} do
    body = ~s({"a":"#{String.duplicate("a", 1_000_001)}"})

    conn =
      send_to("/webhooks/commerce/stripe/#{tenant}", body, [{"content-type", "application/json"}])

    assert response(conn, 413) == ""
    assert Ash.read!(InboxEvent, authorize?: false) == []
  end

  test "only a post is a message", %{tenant: tenant} do
    conn = get(at_store(), "/webhooks/commerce/stripe/#{tenant}")
    assert conn.status == 404
  end
end
