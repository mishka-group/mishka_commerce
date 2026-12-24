# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.FlowTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.Orders.{Flow, Placing}
  alias MishkaCommerce.Test

  @moduletag :store
  @path "/admin/dashboard/commerce/flow"
  @keeper ["admin:dashboard:commerce:extend"]
  @wrapping %{name: "Gift wrapping", who: "packing", target_hours: 12, after: "paid"}

  setup %{site: site} = context,
    do: Map.put(context, :keeper, admin_conn(site, @keeper))

  defp by(store), do: [tenant: store.site.id, actor: Test.actor(store, @keeper)]
  defp labels(store), do: for(step <- Flow.steps(store.site.id), do: step.label)
  defp step(store, key), do: store.site.id |> Flow.all() |> Enum.find(&(&1.key == key))

  defp open(conn, path \\ @path) do
    {:ok, view, _html} = live(conn, path)
    at_rest(view)
    view
  end

  defp press(view, testid) do
    view |> element("[data-testid='#{testid}']") |> render_click()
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

  defp said(view), do: view |> element("[data-role=gervaz-toast]") |> render() |> unmarked()

  defp placed!(%{site: site, profile: profile}) do
    one = Amount.of(profile.currency, 1)
    costs = %{quantity: 1, unit: one, total: one}
    line = Map.merge(costs, %{reference: "one", name: "Glaze book", delivered: false})

    {:ok, snapshot} =
      Snapshot.builder(%{
        currency: profile.currency,
        lines: [line],
        items: one,
        total: one
      })

    {:ok, order} = Placing.by_hand(Ash.UUIDv7.generate(), snapshot, tenant: site.id)
    order
  end

  describe "who may" do
    test "an admin without the permission sees no page", %{site: site} do
      conn = admin_conn(site, ["admin:dashboard:commerce:order"])
      assert {:error, {kind, _to}} = live(conn, @path)
      assert kind in [:redirect, :live_redirect]
    end

    test "a master on All stores picks the store first", %{conn: conn} do
      view = open(conn)
      assert has_element?(view, "#commerce-flow-store-pick")
      refute has_element?(view, "[data-testid=commerce-flow-steps-card]")
    end
  end

  test "a new store has the five steps, and a press opens one and keeps it in the address",
       context do
    view = open(context.keeper)
    cards = words(view, "commerce-flow-steps-card")
    for name <- ~w(Placed Paid Packed Shipped Delivered), do: assert(cards =~ name)
    assert words(view, "commerce-flow-stat-steps") =~ "5 always there"

    render_click(view, "step_open", %{"key" => "packed"})
    assert_patch(view, @path <> "?step=packed")
    at_rest(view)
    assert words(view, "commerce-flow-step") =~ "3. Packed"

    assert has_element?(
             view,
             "[data-testid=commerce-flow-steps-card] [aria-current=true]",
             "Packed"
           )

    assert words(view, "commerce-flow-step-fixed") =~ "cannot be deleted"
    refute has_element?(view, "[data-testid=commerce-flow-step-remove]")
  end

  test "an order that is placed elsewhere is counted on an open page", context do
    view = open(context.keeper)
    assert words(view, "commerce-flow-steps-card") =~ "No order waits"
    placed!(context.store)
    at_rest(view)
    assert words(view, "commerce-flow-steps-card") =~ "1 order waits"
  end

  test "a step without a name says only that", context do
    view = open(context.keeper)
    press(view, "commerce-flow-add-open")
    html = view |> element("#commerce-flow-add form") |> render_submit()
    assert html =~ "Name is required"
    refute html =~ "Who does it is required"
    refute html =~ "Target, in hours is required"
  end

  test "a step of the store's own is added, and opened", %{store: store} = context do
    view = open(context.keeper)
    press(view, "commerce-flow-add-open")

    fill(view, "commerce-flow-add", %{
      "name" => "Gift wrapping",
      "after" => "paid",
      "who" => "packing",
      "target_hours" => "12"
    })

    assert labels(store) == ["Placed", "Paid", "Gift wrapping", "Packed", "Shipped", "Delivered"]
    assert said(view) =~ "Gift wrapping is a step of"
    assert words(view, "commerce-flow-step") =~ "3. Gift wrapping"
    refute has_element?(view, "[data-testid=commerce-flow-step-renamed]")

    press(view, "commerce-flow-step-edit")
    form = view |> element("#commerce-flow-edit") |> render() |> unmarked()
    assert form =~ ~s(value="Gift wrapping")
    assert form =~ "Up to 24 characters."
    refute form =~ "It first was"
  end

  test "the card says when a step is reached, and the times show the whole way", context do
    %{store: store} = context
    Ash.Seed.update!(step(store, "packed"), %{took_seconds: 180_000, took_count: 3})
    Ash.Seed.update!(step(store, "delivered"), %{age_seconds: 400_000, took_count: 3})
    view = open(context.keeper, @path <> "?step=paid")
    assert words(view, "commerce-flow-step") =~ "Always there"
    assert words(view, "commerce-flow-step") =~ "Reached when: the money arrives."
    assert words(view, "commerce-flow-times-way") =~ "4.6 days"
    assert words(view, "commerce-flow-times-slow") =~ "Packed"
    assert words(view, "commerce-flow-time-placed") =~ "At once"
    assert words(view, "commerce-flow-times-legend") =~ "Real time"
  end

  test "a name that is taken stays in the form with the reason", %{store: store} = context do
    view = open(context.keeper)
    press(view, "commerce-flow-add-open")

    fill(view, "commerce-flow-add", %{
      "name" => "packed",
      "after" => "paid",
      "who" => "packing",
      "target_hours" => "12"
    })

    assert view |> element("#commerce-flow-add") |> render() =~ "Another step has this name."
    assert length(labels(store)) == 5
  end

  test "a core step is renamed, and has its first name back", %{store: store} = context do
    view = open(context.keeper, @path <> "?step=packed")
    press(view, "commerce-flow-step-edit")

    fill(view, "commerce-flow-edit", %{
      "name" => "Boxed",
      "who" => "warehouse",
      "target_hours" => "30"
    })

    assert %{label: "Boxed", who: "warehouse", target_hours: 30} = step(store, "packed")
    assert words(view, "commerce-flow-step-renamed") =~ "It first was Packed."
    assert words(view, "commerce-flow-step-first-name") == "Go back to \"Packed\""
    press(view, "commerce-flow-step-first-name")
    assert %{label: "Packed", target_hours: 30} = step(store, "packed")
    undo(view)
    assert %{label: "Boxed"} = step(store, "packed")
  end

  test "what is pressed is the step that was drawn, whichever was chosen since",
       %{store: store} = context do
    view = open(context.keeper, @path <> "?step=paid")
    paid = step(store, "paid").id
    render_click(view, "step_open", %{"key" => "packed"})
    at_rest(view)

    view |> with_target("#commerce-flow-edit-host") |> render_click("open", %{record_id: paid})
    at_rest(view)
    window = view |> element("#commerce-flow-edit") |> render() |> unmarked()
    assert window =~ "Change the step Paid"
    fill(view, "commerce-flow-edit", %{"name" => "Settled"})
    assert "Settled" in labels(store)
    assert "Packed" in labels(store)

    render_click(view, "step_sees", %{"id" => paid})
    refute step(store, "paid").buyer_sees
    assert step(store, "packed").buyer_sees
  end

  test "a step moves, is deleted after a question, and Undo brings it back", context do
    %{store: store} = context
    %{id: id, key: key} = MishkaCommerce.add_flow_step!(@wrapping, by(store))
    view = open(context.keeper, @path <> "?step=" <> key)

    send(view.pid, {:row_action, "move", %{"id" => id, "to" => 3}})
    at_rest(view)
    assert labels(store) == ["Placed", "Paid", "Packed", "Gift wrapping", "Shipped", "Delivered"]
    undo(view)
    assert Enum.at(labels(store), 2) == "Gift wrapping"

    press(view, "commerce-flow-step-remove")
    assert render(view) =~ "Delete the step"
    agree(view)
    assert length(labels(store)) == 5
    undo(view)
    assert Enum.at(labels(store), 2) == "Gift wrapping"
  end

  test "the buyer sees a step or not", %{store: store} = context do
    view = open(context.keeper, @path <> "?step=packed")
    press(view, "commerce-flow-step-sees")
    refute step(store, "packed").buyer_sees
    refute words(view, "commerce-flow-buyer-steps") =~ "Packed"
    undo(view)
    assert step(store, "packed").buyer_sees
  end

  test "a step over its target is named with a way to it", %{store: store} = context do
    Ash.Seed.update!(step(store, "packed"), %{took_seconds: 180_000, took_count: 3})
    view = open(context.keeper, @path <> "?step=paid")

    assert words(view, "commerce-flow-tip") =~
             "Packed takes 2.1 days, and its target is 24 hours."

    press(view, "commerce-flow-open-slow")
    assert words(view, "commerce-flow-step") =~ "over the target"
  end
end
