# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.RulesTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Sales, only: [now: 2, sold: 3]

  alias MishkaCommerce.Custom.RuleRun
  alias MishkaCommerce.Events
  alias MishkaCommerce.Extend.Happening
  alias MishkaCommerce.{Settings, Test}
  alias MishkaCommerce.Test.World

  @moduletag :store
  @path "/admin/dashboard/commerce/rules"
  @settings ["admin:dashboard:commerce:settings"]
  @keeper @settings ++
            ["admin:dashboard:commerce:order", "admin:dashboard:commerce:order_move"]
  @hold %{"field" => "hold"}
  @over_100 %{
    "field" => "total",
    "op" => "over",
    "value" => %{"amount" => "100.00", "currency" => "USD"}
  }

  setup %{site: site} = context,
    do: Map.put(context, :keeper, admin_conn(site, @keeper))

  defp by(store), do: [tenant: store.site.id, actor: Test.actor(store, @keeper)]

  defp rule!(store, facts \\ %{}) do
    %{name: "Check", event: "order.paid", steps: [@hold]}
    |> Map.merge(facts)
    |> MishkaCommerce.add_rule!(by(store))
  end

  defp rules(store), do: MishkaCommerce.list_rules!(by(store))

  defp selling(store) do
    %{World.world() | here: :shop, stores: %{shop: store}} |> World.person(:owner)
  end

  defp paid(world, name) do
    %{site_id: site_id} = order = now(world, name)
    :ok = Happening.note(Events.order_paid(), %{order: order}, site_id)
    Oban.drain_queue(queue: :commerce_told)
    world
  end

  defp works, do: AshOban.Test.schedule_and_run_triggers({RuleRun, :perform})

  defp open(conn, path \\ @path) do
    {:ok, view, _html} = live(conn, path)
    at_rest(view)
    view
  end

  defp press(view, testid) do
    view |> element("[data-testid='#{testid}']") |> render_click()
    at_rest(view)
  end

  defp turn(view, rule) do
    view |> element("#commerce-rules-turn-#{rule.id}") |> render_click()
    at_rest(view)
  end

  defp fill(view, window, values) do
    at_rest(view)
    view |> element("##{window} form") |> render_submit(%{"form" => values})
    at_rest(view)
  end

  defp agree(view) do
    view |> element("[data-role=gervaz-question] form") |> render_submit()
    at_rest(view)
  end

  defp undo(view) do
    view |> element("[data-role=gervaz-toast] button", "Undo") |> render_click()
    at_rest(view)
  end

  defp said(view) do
    view
    |> render()
    |> LazyHTML.from_document()
    |> LazyHTML.query("[data-role=gervaz-toast]")
    |> LazyHTML.text()
    |> unmarked()
  end

  describe "who may" do
    test "an admin without the permission sees no page", %{site: site} do
      conn = admin_conn(site, ["admin:dashboard:commerce:order"])
      assert {:error, {kind, _to}} = live(conn, @path)
      assert kind in [:redirect, :live_redirect]
    end

    test "a master on All stores picks the store first", %{conn: conn} do
      view = open(conn)
      assert has_element?(view, "#commerce-rules-store-pick")
      refute has_element?(view, "[data-testid=commerce-rules-card]")
    end

    test "who may not read orders is not told which order it ran on", context do
      %{store: store, site: site} = context
      rule!(store)
      %{number: number} = store |> selling() |> sold(:one, []) |> paid(:one) |> World.thing(:one)
      works()

      assert context.keeper |> open() |> words("commerce-rules-chosen") =~ number
      view = site |> admin_conn(@settings) |> open()
      assert words(view, "commerce-rules-chosen") =~ "An order"
      refute words(view, "commerce-rules-chosen") =~ number
      press(view, "commerce-rules-try")
      assert words(view, "commerce-rules-tried") =~ "a permission you do not have: the orders"
    end
  end

  test "a rule is made in the form, and taken back by the toast", %{store: store} = context do
    view = open(context.keeper)
    assert words(view, "commerce-rules-card") =~ "No rule of your own yet"
    press(view, "commerce-rules-add")

    fill(view, "commerce-rules-new", %{
      "name" => "Large orders",
      "event" => "order.paid",
      "conditions" => %{"0" => %{"field" => "total", "op" => "over", "value" => "150"}},
      "steps" => %{"0" => %{"field" => "hold"}, "1" => %{"field" => "note", "value" => "Look"}}
    })

    assert [%{name: "Large orders", on: true} = rule] = rules(store)
    assert [%{"field" => "total", "value" => %{"amount" => "150.00"}}] = rule.conditions
    assert [@hold, %{"field" => "note", "value" => "Look"}] = rule.steps
    assert said(view) =~ "\"Large orders\" is on. It is checked each time this happens"

    card = words(view, "commerce-rules-card")
    assert card =~ "The money arrived"
    assert card =~ "Order total is over $150.00"
    assert card =~ "Hold the order"
    assert card =~ "It has not run yet."
    undo(view)
    assert rules(store) == []
  end

  test "a line that is not filled in stays in the form with the reason",
       %{store: store} = context do
    view = open(context.keeper)
    press(view, "commerce-rules-add")

    fill(view, "commerce-rules-new", %{
      "name" => "Note",
      "event" => "order.paid",
      "steps" => %{"0" => %{"field" => "note", "value" => ""}}
    })

    assert view |> element("#commerce-rules-new") |> render() =~
             "Fill in the value, or remove this line."

    assert rules(store) == []
  end

  test "a template opens the form filled in, and says what it would have done", context do
    context.store |> selling() |> sold(:one, costs: "200.00") |> paid(:one)
    view = open(context.keeper)
    press(view, "commerce-rules-template-check")
    form = view |> element("#commerce-rules-new") |> render() |> unmarked()
    assert form =~ "Check a large order by hand"
    assert form =~ "It would have run on 0 of the 1 order"
  end

  test "a rule is changed, and saving it as it is says so", %{store: store} = context do
    rule = rule!(store, %{conditions: [@over_100]})
    view = open(context.keeper)
    press(view, "commerce-rules-edit-open")

    same = %{
      "name" => "Check",
      "event" => "order.paid",
      "conditions" => %{"0" => %{"field" => "total", "op" => "over", "value" => "100"}},
      "steps" => %{"0" => %{"field" => "hold"}}
    }

    fill(view, "commerce-rules-edit", same)
    assert said(view) =~ "Nothing changed in \"Check\"."
    press(view, "commerce-rules-edit-open")
    fill(view, "commerce-rules-edit", %{same | "name" => "Look twice"})
    assert %{name: "Look twice"} = MishkaCommerce.get_rule!(rule.id, by(store))
    assert said(view) =~ "\"Look twice\" is saved: 1 condition, 1 step."
  end

  test "a switch turns it off, and Undo on again", %{store: store} = context do
    rule = rule!(store)
    view = open(context.keeper)
    turn(view, rule)
    assert [%{on: false}] = rules(store)
    assert words(view, "commerce-rules-card") =~ "Off."
    undo(view)
    assert [%{on: true}] = rules(store)
  end

  test "it is deleted after a question, and Undo brings it back", %{store: store} = context do
    rule!(store)
    view = open(context.keeper)
    press(view, "commerce-rules-remove")
    assert [_still_there] = rules(store)
    agree(view)
    assert rules(store) == []
    undo(view)
    assert [%{name: "Check"}] = rules(store)
  end

  test "the one that is pressed is in the address", %{store: store} = context do
    rule!(store, %{name: "One"})
    two = rule!(store, %{name: "Two"})
    view = open(context.keeper)
    assert words(view, "commerce-rules-chosen") =~ "One"
    render_click(view, "pick", %{"id" => two.id})
    assert_patch(view, @path <> "?rule=#{two.id}")
    at_rest(view)
    assert words(view, "commerce-rules-chosen") =~ "Two"
  end

  test "an address of a rule that is deleted says so, and shows no other", context do
    rule!(context.store, %{name: "One"})
    gone = rule!(context.store, %{name: "Two"})
    MishkaCommerce.archive_rule!(gone, tenant: context.store.site_id, authorize?: false)
    view = open(context.keeper, @path <> "?rule=#{gone.id}")
    assert words(view, "commerce-rules-gone") =~ "This rule is deleted"
    refute has_element?(view, "[data-testid=commerce-rules-chosen]")
  end

  test "it is tried on the real orders, and does nothing to them", %{store: store} = context do
    rule!(store, %{conditions: [@over_100]})
    world = selling(store) |> sold(:big, costs: "200.00") |> sold(:small, costs: "9.00")
    paid(world, :big)
    paid(world, :small)
    view = open(context.keeper)
    press(view, "commerce-rules-try")
    assert words(view, "commerce-rules-tried") =~ "on 1 of the last 2 orders"
    assert words(view, "commerce-rules-tried") =~ World.thing(world, :big).number

    held =
      MishkaCommerce.Orders.Order
      |> Ash.read!(tenant: store.site.id, authorize?: false)
      |> Enum.filter(&(&1.state == :on_hold))

    assert held == []
    press(view, "commerce-rules-try")
    refute has_element?(view, "[data-testid=commerce-rules-tried]")
  end

  test "a run that failed is told in the list and tried again", %{store: store} = context do
    rule!(store)
    world = selling(store) |> sold(:one, [])
    Test.answer(store, Events.order_before_change(), fn _payload -> {:refuse, "Not today."} end)
    paid(world, :one)
    works()
    view = open(context.keeper)
    assert words(view, "commerce-rules-card") =~ "1 run failed"
    assert words(view, "commerce-rules-card") =~ "It has not worked yet."
    refute words(view, "commerce-rules-card") =~ "It has not run yet."
    assert words(view, "commerce-rules-chosen") =~ "Not today."
    Test.answer(store, Events.order_before_change(), fn payload -> {:ok, payload} end)
    view |> element("[data-testid=commerce-rules-chosen] button", "Try again") |> render_click()
    at_rest(view)
    works()
    at_rest(view)
    refute words(view, "commerce-rules-card") =~ "failed"
    assert words(view, "commerce-rules-chosen") =~ "Done"
  end

  test "a built-in switch is the same one as on its own page", %{store: store} = context do
    key = "commerce.stock.hide_sold_out"
    before = Settings.get(key, store.site.id)
    view = open(context.keeper)
    press(view, "commerce-rules-setting-#{key}")
    assert Settings.get(key, store.site.id) == not before
    assert said(view) =~ "here and on the page Settings"
    undo(view)
    assert Settings.get(key, store.site.id) == before
  end

  test "a switch the person may not turn stays as it is", %{store: store} = context do
    key = "commerce.storefront.sitemap"
    before = Settings.get(key, store.site.id)
    view = open(context.keeper)
    render_click(view, "setting", %{"key" => key})
    at_rest(view)
    assert Settings.get(key, store.site.id) == before
  end
end
