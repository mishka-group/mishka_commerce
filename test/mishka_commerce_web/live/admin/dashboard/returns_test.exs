# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.ReturnsTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.{Parcels, Returns, Sales}
  import MishkaCommerce.Test.Stock, only: [stocked: 3]
  import MishkaCommerce.Test.World, only: [person: 2]

  alias MishkaCommerce.Returns.{Reasons, Rules}
  alias MishkaCommerce.Test.{Catalogue, World}

  @moduletag :store
  @path "/admin/dashboard/commerce/returns"
  @owner ["admin:dashboard:commerce:*"]

  setup %{store: store} do
    {:ok, world} = World.builder(%{here: :shop, stores: %{shop: store}})
    world = world |> person(:owner) |> Catalogue.live(:mug) |> stocked(:mug, 10)
    %{world: world |> bought(:order, mug: 3) |> arrives(:order)}
  end

  defp open(site, address \\ @path) do
    {:ok, view, _html} = live(admin_conn(site, @owner), address)
    at_rest(view)
    view
  end

  defp press(view, control) do
    view |> element("[data-testid=commerce-returns-#{control}]") |> render_click()
    at_rest(view)
  end

  defp save(view, window, values) do
    view |> element("##{window} form") |> render_submit(%{"form" => values})
    at_rest(view)
  end

  test "it opens with what waits for an answer, and the button of a row says yes", context do
    %{site: site, world: world} = context

    world =
      world
      |> buyer_asks(:back, :order, [mug: 1], words: "It hums.", reason: "faulty")
      |> buyer_asks(:other, :order, mug: 1)
      |> does_return(:decline, :other, %{decline_reason: "It was used."})

    view = open(site)
    page = render(view)
    assert page =~ "It hums."
    refute page =~ "It was used."
    assert words(view, "commerce-returns-stat-asked") =~ "1"

    view |> element("[data-testid=commerce-returns-row] button", "Approve") |> render_click()
    at_rest(view)
    assert_return(world, :back, state: :approved)
    assert words(view, "commerce-returns-stat-on-way") =~ "1"
  end

  test "a search finds a return by its buyer, its order and its piece", context do
    %{site: site, world: world} = context
    world = buyer_asks(world, :back, :order, mug: 1)
    number = now(world, :order).number

    for text <- [number, "Mug", "mara"] do
      view = open(site, @path <> "?" <> URI.encode_query(%{"returns_filter_q" => text}))
      assert render(view) =~ number, "nothing for #{text}"
    end

    view = open(site, @path <> "?returns_filter_q=nobody")
    refute render(view) =~ number
  end

  test "the rules are one form, and Undo brings the old ones back", context do
    %{site: site, store: store} = context
    view = open(site)
    press(view, "change-rules")
    save(view, "commerce-returns-rules-form", %{"days" => "14", "approve" => "true"})
    assert Rules.days(store.site.id) == 14
    assert Rules.on?(:approve, store.site.id)

    view |> element("[data-role=gervaz-toast] button", "Undo") |> render_click()
    at_rest(view)
    assert Rules.days(store.site.id) == 30
    refute Rules.on?(:approve, store.site.id)
  end

  test "a reason has the words of the store, one is hidden, and one is its own", context do
    %{site: site, store: store} = context
    view = open(site)
    press(view, "reason-edit-mistake")

    save(view, "commerce-returns-reason-form", %{
      "label" => "I took the wrong one",
      "icon" => "heart",
      "hidden" => "false"
    })

    assert %{label: "I took the wrong one", icon: "heart"} =
             Reasons.find("mistake", store.site.id)

    press(view, "reason-edit-too_late")
    save(view, "commerce-returns-reason-form", %{"label" => "Late", "hidden" => "true"})
    assert Reasons.find("too_late", store.site.id) == nil

    press(view, "reason-new")
    save(view, "commerce-returns-reason-form", %{"label" => "Too small", "icon" => "ruler"})
    assert Enum.any?(Reasons.all(store.site.id), &(&1.own and &1.label == "Too small"))
    assert render(view) =~ "Too small"
  end
end
