# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.OverviewBoardTest do
  @moduledoc "The cards of the Overview: who sees which, how they stay live, and what each person makes of them."

  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Sales

  alias MishkaCmsCore.Runtime.States.SettingsState
  alias MishkaCommerce.{Events, Test}
  alias MishkaCommerce.Test.Hooks.CoffeeCard
  alias MishkaCommerce.Test.World
  alias MishkaCommerceWeb.Parts.Overview.{Best, Cards, Frame}

  @moduletag :store
  @path "/admin/dashboard/commerce"
  @owner ["admin:dashboard:commerce:*"]
  @clerk ["admin:dashboard:commerce:order"]

  setup %{store: store, site: site} = context do
    SettingsState.put(site.id, "mishka_commerce.installed", "0.0.1")
    on_exit(fn -> SettingsState.delete(site.id, "mishka_commerce.installed") end)
    {:ok, world} = World.builder(%{here: :shop, stores: %{shop: store}})
    Map.put(context, :world, world)
  end

  defp open(site, names \\ @owner, more \\ "") do
    {:ok, view, _html} = live(admin_conn(site, names), @path <> more)
    at_rest(view)
    view
  end

  defp card?(view, name), do: has_element?(view, "[data-testid=commerce-overview-#{name}]")
  defp says(view, name), do: words(view, "commerce-overview-" <> name)

  defp tell(view, message) do
    send(view.pid, message)
    at_rest(view)
  end

  test "a new store reads what to do first, and no empty chart", %{site: site} do
    view = open(site)
    steps = says(view, "first-steps")
    assert steps =~ "Put a product on sale"
    assert steps =~ "Open the store"
    assert card?(view, "needs")
    refute card?(view, "doing")
    refute has_element?(view, "button", "Customize")
  end

  test "its first order brings the numbers, with no reload", %{site: site, world: world} do
    view = open(site)
    sold(world, :one, costs: "80.00")
    at_rest(view)

    refute card?(view, "first-steps")
    assert says(view, "today-sales") == "$80.00"
    assert says(view, "doing") =~ "$80.00"
  end

  test "an order that comes moves today, and a paused page waits", %{site: site, world: world} do
    world = sold(world, :one, costs: "80.00")
    view = open(site)
    assert says(view, "today-orders") =~ "Orders today 1"

    render_hook(view, "live_hold", %{})
    sold(world, :two, costs: "20.00")
    at_rest(view)
    assert says(view, "today-sales") == "$80.00"

    render_hook(view, "live_release", %{})
    at_rest(view)
    assert says(view, "today-sales") == "$100.00"
    assert says(view, "latest") =~ thing_number(world, :one)
  end

  defp thing_number(world, name), do: World.thing(world, name).number

  test "the sales are those the Orders page says", %{site: site, world: world} do
    world |> sold(:one, costs: "80.00") |> sold(:two, costs: "20.00")
    sales = says(open(site), "today-sales")
    {:ok, orders, _html} = live(admin_conn(site, @owner), @path <> "/orders")
    at_rest(orders)
    assert words(orders, "commerce-orders-stats") =~ sales
  end

  test "a lens shows its cards, and the days of the chart are in the address", %{
    site: site,
    world: world
  } do
    sold(world, :one)
    view = open(site, @owner, "?lens=money")
    assert card?(view, "money") and card?(view, "needs")
    refute card?(view, "stages")

    view |> element("[data-testid=commerce-overview-range] button", "7 days") |> render_click()
    assert_patch(view, @path <> "?lens=money&range=week")
    at_rest(view)
    assert chart_points(view) == 7
    assert chart_points(open(site, @owner, "?range=year")) == 12
  end

  defp chart_points(view) do
    view
    |> render()
    |> LazyHTML.from_document()
    |> LazyHTML.query("[data-testid=commerce-overview-doing-chart] li")
    |> Enum.count()
  end

  test "each person arranges their own, and what waits cannot be hidden", %{
    site: site,
    world: world
  } do
    sold(world, :one)
    conn = admin_conn(site, @owner)
    {:ok, view, _html} = live(conn, @path)
    at_rest(view)

    for id <- ["commerce_best", "commerce_needs"],
        do: render_hook(view, "hide", %{"id" => id})

    {:ok, again, _html} = live(conn, @path)
    at_rest(again)
    refute card?(again, "best")
    assert card?(again, "needs")
    assert card?(open(site), "best")
  end

  test "a card is of who may see what is in it", %{site: site, world: world} do
    sold(world, :one)
    view = open(site, @clerk)
    assert card?(view, "today") and card?(view, "latest")
    for name <- ~w(money ways buyers codes stock searches stores), do: refute(card?(view, name))
    refute has_element?(view, "[data-testid=commerce-overview-goal-set]")
    refute card?(view, "today-seen")
  end

  test "a master on All stores reads each store by itself", %{conn: conn, world: world} do
    sold(world, :one, costs: "80.00")
    {:ok, view, _html} = live(conn, @path)
    at_rest(view)
    assert says(view, "stores") =~ "$80.00"
    refute card?(open(World.store(world).site), "stores")
  end

  test "the goal is set from the band, by who may change the store", %{site: site, world: world} do
    sold(world, :one, costs: "80.00")
    view = open(site)
    assert says(view, "goal") =~ "No goal for the month"

    view |> element("[data-testid=commerce-overview-goal-set]") |> render_click()
    at_rest(view)

    view
    |> element("#commerce-overview-goal form")
    |> render_submit(%{"form" => %{"goal" => "800"}})

    at_rest(view)
    assert says(view, "goal") =~ "10%"
    assert says(view, "goal") =~ "$80.00 of $800.00"
  end

  test "a card of a plugin stands among them, and goes with its switch", %{
    site: site,
    store: store,
    world: world
  } do
    sold(world, :one)
    Test.plug_in(store, CoffeeCard)
    view = open(site)
    key = CoffeeCard.key()
    assert says(view, "card-#{key}") =~ "Coffee"
    render_hook(view, "set_span", %{"id" => key, "span" => "4"})
    assert card?(view, "card-#{key}")

    Test.switch!(store, key, false)
    at_rest(view)
    refute card?(view, "card-#{key}")
    assert card?(view, "today")
  end

  test "a card that could not be read says so, and offers to try again" do
    widget = Enum.find(Cards.own(), &(&1.id == "commerce_best"))
    data = Frame.read(__MODULE__, :broken, [])
    said = render_component(&Best.render/1, widget: widget, data: data, current_user: nil)

    assert said =~ "This card could not be read"
    assert said =~ "commerce_card_again"
    refute said =~ "a secret of the database"
  end

  @doc false
  def broken, do: raise("a secret of the database")

  test "try again reads that card alone", %{site: site, world: world} do
    world = sold(world, :one, customer_name: "Mara Voss")
    view = open(site)
    assert says(view, "latest") =~ "Mara Voss"

    order = World.thing(world, :one)
    Ash.Seed.update!(order, %{customer_name: "Ada Holm"}, tenant: site.id)
    render_hook(view, "commerce_card_again", %{"id" => "commerce_latest"})
    at_rest(view)
    assert says(view, "latest") =~ "Ada Holm"
  end

  test "news of the shop that names nothing here changes nothing", %{site: site, world: world} do
    sold(world, :one)
    view = open(site)
    tell(view, :commerce_hour)
    tell(view, {:commerce, "deliveries", :created, %{id: "x", site_id: site.id}})
    assert card?(view, "today")
    assert Events.overview_cards() == "commerce:overview:cards"
  end
end
