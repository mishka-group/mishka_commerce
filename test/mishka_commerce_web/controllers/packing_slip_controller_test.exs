# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.PackingSlipControllerTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Sales
  import Plug.Conn, only: [put_req_header: 3]

  alias MishkaCmsCore.ErrorsExceptions.NotFoundError
  alias MishkaCommerce.Test.World
  alias MishkaCommerceWeb.PackingSlipController

  @moduletag :store
  @reader ["admin:dashboard:commerce:order"]

  setup %{store: store} do
    {:ok, world} = World.builder(%{here: :shop, stores: %{shop: store}})

    lines = [
      %{
        reference: "1",
        name: "Mug & <b>cup</b>",
        quantity: 2,
        unit_minor: 2500,
        total_minor: 5000
      }
    ]

    %{world: sold(world, :sale, customer_name: "Mara Voss", lines: lines)}
  end

  defp slip(conn, orders), do: get(conn, PackingSlipController.path(Enum.map(orders, & &1.id)))

  test "opens as a browser asks for it, with what to pack and no price", %{
    site: site,
    world: world
  } do
    conn =
      site
      |> admin_conn(@reader)
      |> put_req_header("accept", "text/html,application/xhtml+xml,*/*;q=0.8")
      |> slip([World.thing(world, :sale)])

    page = html_response(conn, 200)
    assert page =~ World.thing(world, :sale).number
    assert page =~ "Mug &amp; &lt;b&gt;cup&lt;/b&gt;"
    refute page =~ "50.00"
    assert length(String.split(page, "<html")) == 2
  end

  test "of an order that must not go yet says so on the paper", %{site: site, world: world} do
    world = sold(world, :waits, paid: false)
    conn = admin_conn(site, @reader)
    paper = fn name -> conn |> slip([World.thing(world, name)]) |> html_response(200) end
    assert paper.(:waits) =~ "Not paid yet. Do not send it yet."
    refute paper.(:sale) =~ "Do not send it"
  end

  test "of another store is not there", %{site: site, world: world} do
    theirs = world |> World.store(:tea) |> sold(:sale)
    conn = admin_conn(site, @reader)
    assert_raise NotFoundError, fn -> slip(conn, [World.thing(theirs, :sale)]) end
  end
end
