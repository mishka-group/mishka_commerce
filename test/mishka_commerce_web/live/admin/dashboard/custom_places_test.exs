# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.CustomPlacesTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Custom, only: [custom: 2, custom: 3, field: 3]

  alias MishkaCommerce.Test.{Catalogue, Sales, World}

  @moduletag :store
  @pages "/admin/dashboard/commerce"
  @editor "#commerce-product-editor-form"

  setup %{store: store, site: site} do
    world =
      %{World.world() | here: :shop, stores: %{shop: store}}
      |> World.person(:owner)
      |> field(:shelf, [])
      |> field(:batch, record: :variant, kind: "number")
      |> field(:vat, record: :order)
      |> field(:trade, record: :customer, kind: "yes_no")
      |> field(:season, record: :collection, kind: "choice", choices: ["Winter", "Spring"])

    %{world: world, conn: admin_conn(site, ["admin:dashboard:commerce:*"])}
  end

  defp open(conn, path) do
    {:ok, view, _html} = live(conn, @pages <> path)
    at_rest(view)
    view
  end

  defp press(view, testid) do
    view |> element("[data-testid='#{testid}']") |> render_click()
    at_rest(view)
  end

  defp fill(view, window, custom) do
    view |> element("##{window} form") |> render_submit(%{"form" => %{"custom" => custom}})
    at_rest(view)
  end

  test "the editor saves a product's and a variant's fields with the product", context do
    world = Catalogue.live(context.world, :mug)
    %{id: variant} = Catalogue.variant(world, :mug)
    view = open(context.conn, "/products/#{World.thing(world, :mug).id}/edit")
    assert words(view, "commerce-editor-card-custom") =~ "Shelf"

    form = %{
      "custom" => %{"custom.shelf" => "B4"},
      "draft" => %{
        "variants" => %{
          variant => %{"custom" => %{"custom.batch" => "118", "_unused_custom.batch" => ""}}
        }
      }
    }

    view |> element(@editor) |> render_change(%{"form" => form})
    at_rest(view)
    view |> form(@editor) |> render_submit()
    at_rest(view)

    assert custom(world, :mug) == %{"custom.shelf" => "B4"}
    assert %{custom: %{"custom.batch" => batch}} = Catalogue.variant(world, :mug)
    assert to_string(batch) == "118"
  end

  test "a value that is wrong stops the save of the product, and is said at its field", context do
    world = Catalogue.live(context.world, :mug)
    %{id: variant} = Catalogue.variant(world, :mug)
    view = open(context.conn, "/products/#{World.thing(world, :mug).id}/edit")
    draft = %{"variants" => %{variant => %{"custom" => %{"custom.batch" => "many"}}}}
    view |> element(@editor) |> render_change(%{"form" => %{"draft" => draft}})
    at_rest(view)
    view |> form(@editor) |> render_submit()
    at_rest(view)
    assert Catalogue.variant(world, :mug).custom == %{}
  end

  test "an order's fields are filled in on its page", context do
    world = Sales.sold(context.world, :one)
    view = open(context.conn, "/orders/#{World.thing(world, :one).id}")
    assert words(view, "commerce-order-fields-card") =~ "Nothing is filled in yet."
    press(view, "commerce-order-fields-change")
    fill(view, "commerce-order-fields-form", %{"custom.vat" => "EU-118"})
    assert custom(world, :one, :order) == %{"custom.vat" => "EU-118"}
    assert words(view, "commerce-order-fields-card") =~ "EU-118"
  end

  test "a customer's fields are filled in on their page", context do
    world = MishkaCommerce.Test.Buyers.customer(context.world, :ana)
    view = open(context.conn, "/customers/#{World.thing(world, :ana).id}")
    press(view, "commerce-customer-fields-change")
    fill(view, "commerce-customer-fields-form", %{"custom.trade" => "true"})
    assert custom(world, :ana, :customer) == %{"custom.trade" => true}
    assert words(view, "commerce-customer-fields-card") =~ "Yes"
  end

  test "a collection's fields are in the window of its words", context do
    world = Catalogue.collection(context.world, :gifts)
    view = open(context.conn, "/collections/#{World.thing(world, :gifts).id}")
    press(view, "commerce-collection-words-open")
    fill(view, "commerce-collection-words", %{"custom.season" => "Winter"})
    assert custom(world, :gifts, :collection) == %{"custom.season" => "Winter"}
  end
end
