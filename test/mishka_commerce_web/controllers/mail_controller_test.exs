# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.MailControllerTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import Plug.Conn, only: [get_resp_header: 2]

  alias MishkaCommerce.Mail
  alias MishkaCommerce.Mail.Letter
  alias MishkaCommerce.Orders.Placing
  alias MishkaCommerce.Store.Mailboxes
  alias MishkaCommerce.Test.{Sales, World}

  @moduletag :store

  setup %{store: store} do
    %{
      guest: MishkaCmsCore.Test.Admin.build_conn_for_host(),
      world: %World{here: :here, stores: %{here: store}}
    }
  end

  defp placed(world, facts \\ []) do
    {:ok, order} =
      Placing.by_hand(Ash.UUIDv7.generate(), Sales.snapshot(world, facts),
        tenant: World.site_id(world)
      )

    order
  end

  defp key(site, order) do
    {:ok, _letter} = Mail.post(site.id, "shipped", %{once: order.id, order_id: order.id})
    [%{key: key} | _more] = Ash.read!(Letter, tenant: site.id, authorize?: false)
    key
  end

  test "the order behind a link stands there without a word about its buyer", context do
    order = placed(context.world, customer_name: "Mara Kiln")
    conn = get(context.guest, "/commerce/emails/order/" <> key(context.site, order))
    html = html_response(conn, 200)

    assert html =~ order.number
    assert html =~ "Mug"
    refute html =~ "mara@example.com"
    refute html =~ "Mara"
    assert ["no-store"] = get_resp_header(conn, "cache-control")
    assert ["no-referrer"] = get_resp_header(conn, "referrer-policy")
    assert [policy] = get_resp_header(conn, "content-security-policy")
    [_all, nonce] = Regex.run(~r/style-src 'nonce-([^']+)'/, policy)
    assert html =~ ~s(<style nonce="#{nonce}">)
  end

  test "the page says where the order is, as the button Track the parcel promises", context do
    order = placed(context.world)
    path = "/commerce/emails/order/" <> key(context.site, order)

    for {facts, said} <- [
          {%{stage: :shipped}, "It is on its way."},
          {%{stage: :delivered}, "It has arrived."},
          {%{state: :ended}, "This order was cancelled."}
        ] do
      Ash.Seed.update!(order, facts)
      assert context.guest |> get(path) |> html_response(200) =~ said
    end
  end

  test "a wrong key is a page that says so", %{guest: guest} do
    assert guest |> get("/commerce/emails/order/nothing") |> html_response(404) =~ "does not work"
  end

  test "looking at the stop page stops nothing, one press does, and another lets them come again",
       %{guest: guest, site: site} do
    {:ok, key} =
      Ash.transact(MishkaCommerce.Store.Mailbox, fn ->
        Mailboxes.key("mara@example.com", site.id)
      end)

    path = "/commerce/emails/stop/" <> key

    assert guest |> get(path) |> html_response(200) =~ "Stop these emails"
    refute Mailboxes.quiet?("mara@example.com", site.id)

    assert guest |> post(path, %{"List-Unsubscribe" => "One-Click"}) |> html_response(200)
    assert Mailboxes.quiet?("mara@example.com", site.id)

    assert guest |> post(path, %{"again" => "yes"}) |> html_response(200)
    refute Mailboxes.quiet?("mara@example.com", site.id)
  end

  test "a key nobody has reads as one that worked", %{guest: guest} do
    html = guest |> post("/commerce/emails/stop/nobody", %{}) |> html_response(200)
    assert html =~ "no more emails like this"
  end

  test "an order with nothing to pay offers no way to pay", context do
    order = placed(context.world)
    conn = get(context.guest, "/commerce/emails/pay/" <> key(context.site, order))
    refute html_response(conn, 200) =~ "<form"
  end
end
