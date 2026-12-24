# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.ReturnTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.{Parcels, Returns, Sales}
  import MishkaCommerce.Test.Pay, only: [connected: 3]
  import MishkaCommerce.Test.Stock, only: [assert_stock: 3, stocked: 3]
  import MishkaCommerce.Test.World, only: [person: 2]

  alias MishkaCommerce.Test.{Catalogue, Orders, Provider, Shop, World}

  @moduletag :store
  @path "/admin/dashboard/commerce/returns/"
  @owner ["admin:dashboard:commerce:*"]
  @desk ["admin:dashboard:commerce:return"]

  setup %{store: store} do
    {:ok, world} = World.builder(%{here: :shop, stores: %{shop: store}})
    bank = Provider.start()

    world =
      world
      |> connected("stripe", mode: :live)
      |> Orders.real()
      |> person(:owner)
      |> Catalogue.live(:mug)
      |> stocked(:mug, 10)
      |> bought(:order, [mug: 2], paid: false)

    order = now(world, :order)
    {:ok, %{checkout: checkout}} = Shop.rest(world, %{id: order.id, total: order.total})
    Shop.paid(world, bank, checkout)
    Shop.drives(world)
    %{world: arrives(world, :order)}
  end

  defp open(site, world, names \\ @owner) do
    {:ok, view, _html} = live(admin_conn(site, names), @path <> World.thing(world, :back).id)
    at_rest(view)
    view
  end

  defp press(view, control) do
    view |> element("[data-testid=commerce-return-#{control}]") |> render_click()
    at_rest(view)
  end

  defp yes(view, reason \\ nil) do
    values = if reason, do: %{"reason" => reason}, else: %{}
    role = if reason, do: "admin-question", else: "gervaz-question"
    view |> element("[data-role=#{role}] form") |> render_submit(values)
    at_rest(view)
  end

  defp there?(view, control), do: has_element?(view, "[data-testid=commerce-return-#{control}]")

  test "yes, it came back and is for sale again, and the money goes back after a question",
       context do
    %{site: site, world: world} = context
    world = buyer_asks(world, :back, :order, [mug: 1], words: "One too many.")
    view = open(site, world)
    assert render(view) =~ "One too many."
    assert words(view, "commerce-return-next") == "Approve"
    press(view, "next")
    assert_return(world, :back, state: :approved)

    assert words(view, "commerce-return-next") == "It came back, sell it again"
    press(view, "next")
    assert_return(world, :back, state: :received, restocked: true)
    assert_stock(world, :mug, on_shelf: 9)

    assert words(view, "commerce-return-next") == "Give the money back"
    press(view, "next")
    assert_return(world, :back, state: :received)
    yes(view)
    assert_return(world, :back, state: :settled, given: "10.00")
    assert words(view, "commerce-return-notes") =~ "CN-"
    refute there?(view, "next")
  end

  test "no needs a reason, which the buyer reads", context do
    %{site: site, world: world} = context
    world = buyer_asks(world, :back, :order, mug: 1)
    view = open(site, world)
    press(view, "decline")
    yes(view, "The seal is broken.")
    assert_return(world, :back, state: :declined, decline_reason: "The seal is broken.")
    assert words(view, "commerce-return-declined") =~ "The seal is broken."
    refute there?(view, "next")
  end

  test "the store gives another one in place of the money, and takes that back", context do
    %{site: site, world: world} = context
    world = buyer_asks(world, :back, :order, mug: 1)
    view = open(site, world)
    press(view, "wants-another")
    assert_return(world, :back, wants: :another, asked_wants: :money)
    press(view, "next")
    press(view, "next")
    press(view, "next")
    yes(view)
    assert_return(world, :back, state: :settled, given: nil)
    assert there?(view, "replacement")
    press(view, "take-back-another")
    assert_return(world, :back, state: :received)
  end

  test "the postage and the label of the way back are typed, and a wrong link is refused",
       context do
    %{site: site, world: world} = context
    world = buyer_asks(world, :back, :order, mug: 1)
    view = open(site, world)
    assert there?(view, "no-label")
    press(view, "label-edit")

    save = fn link ->
      view
      |> element("#commerce-return-way form")
      |> render_submit(%{"form" => %{"postage" => "3", "label_url" => link}})

      at_rest(view)
    end

    save.("not a link")
    assert_return(world, :back, label_url: nil)
    save.("https://labels.example/1.pdf")
    assert_return(world, :back, label_url: "https://labels.example/1.pdf", postage: "3.00")
    assert words(view, "commerce-return-due") =~ "7.00"
  end

  test "who answers returns and may not refund gives no money, and sees no order", context do
    %{site: site, world: world} = context

    world =
      world
      |> buyer_asks(:back, :order, mug: 1)
      |> does_return(:approve, :back)
      |> does_return(:receive, :back)

    view = open(site, world, @desk)
    refute there?(view, "next")
    refute there?(view, "order")
    render_click(view, "ask_settle", %{})
    assert_return(world, :back, state: :received)
  end

  test "what a buyer asked for by phone is written down on the page of the order", context do
    %{site: site, world: world} = context
    order = now(world, :order)
    [line] = order.lines
    address = "/admin/dashboard/commerce/orders/" <> order.id
    {:ok, view, _html} = live(admin_conn(site, @owner), address)
    view |> element("[data-testid=commerce-order-back]") |> render_click()
    at_rest(view)

    view
    |> element("#commerce-order-back form")
    |> render_submit(%{
      "form" => %{
        "units" => %{line.id => "2"},
        "reason" => "faulty",
        "wants" => "money",
        "way" => "label",
        "words" => "Both hum."
      }
    })

    {"/admin/dashboard/commerce/returns/" <> id, _flash} = assert_redirect(view)

    assert %{asked_by: :person, faulty: true, words: "Both hum."} =
             MishkaCommerce.get_return!(id, tenant: order.site_id, authorize?: false)
  end

  test "a return that is not here says so", %{site: site} do
    {:ok, view, _html} = live(admin_conn(site, @owner), @path <> Ash.UUID.generate())
    assert there?(view, "not-here")
  end
end
