# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.DevelopersTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  alias AshOban.Test, as: Jobs
  alias MishkaCommerce.Extend.{Keys, Sending, WebhookDelivery}
  alias MishkaCommerce.{Test, TestHosts}
  alias MishkaCommerce.Test.{Catalogue, World}

  @moduletag :store
  @path "/admin/dashboard/commerce/developers"
  @keeper ["admin:dashboard:commerce:developer", "admin:dashboard:commerce:order"]

  defp scope(%{site: site} = store), do: [tenant: site.id, actor: Test.actor(store, @keeper)]

  defp opened(site, names \\ @keeper) do
    {:ok, view, _html} = live(admin_conn(site, names), @path)
    at_rest(view)
    view
  end

  defp pressed(view, action, values) do
    send(view.pid, {:row_action, action, values})
    at_rest(view)
  end

  defp agreed(view) do
    view |> element("[data-role=gervaz-question] form") |> render_submit()
    at_rest(view)
  end

  defp state(view),
    do: inspect(:sys.get_state(view.pid), limit: :infinity, printable_limit: :infinity)

  defp hook!(store) do
    facts = %{secret_url: "https://#{TestHosts.new()}/in", events: ["product.created"]}
    MishkaCommerce.add_webhook!(facts, scope(store))
  end

  defp run, do: Jobs.schedule_and_run_triggers({WebhookDelivery, :deliver}, actor: nil)

  test "who may not is not let in", %{site: site} do
    assert {:error, {_kind, _to}} =
             live(admin_conn(site, ["admin:dashboard:commerce:order"]), @path)
  end

  test "a key is made, shown once, and revoked after a question", %{site: site, store: store} do
    view = opened(site)
    view |> element("[data-testid=commerce-developers-key-open]") |> render_click()
    at_rest(view)

    view
    |> element("#commerce-developers-key form")
    |> render_submit(%{
      "form" => %{"name" => "Till", "rights" => ["orders:read"], "days" => "90"}
    })

    at_rest(view)
    key = words(view, "commerce-developers-once-text")
    assert {:ok, %{name: "Till"} = kept} = Keys.open(key)

    view |> element("[data-testid=commerce-developers-once-done]") |> render_click()
    at_rest(view)
    refute render(view) =~ key
    refute state(view) =~ key
    refute render(opened(site)) =~ key
    assert words(view, "commerce-developers-keys-card") =~ "Till"

    pressed(view, "key_revoke", %{"id" => kept.id})
    assert unmarked(render(view)) =~ "Revoke the key Till?"
    assert {:ok, _still} = Keys.open(key)
    agreed(view)
    assert Keys.open(key) == :error
    assert MishkaCommerce.api_keys!(scope(store)) == []
  end

  test "an address is added with its secret shown once, and one into the own network is refused",
       %{
         site: site,
         store: store
       } do
    view = opened(site)
    view |> element("[data-testid=commerce-developers-hook-open]") |> render_click()
    at_rest(view)
    assert view |> element("#commerce-developers-hook") |> render() =~ "Add a webhook"
    form = element(view, "#commerce-developers-hook form")

    render_submit(form, %{
      "form" => %{"secret_url" => "https://127.0.0.1/in", "events" => ["order.paid"]}
    })

    at_rest(view)
    assert MishkaCommerce.webhooks!(scope(store)) == []

    host = TestHosts.new()

    render_submit(form, %{
      "form" => %{"secret_url" => "https://#{host}/in", "events" => ["order.paid"]}
    })

    at_rest(view)
    assert [%{on: true}] = MishkaCommerce.webhooks!(scope(store))
    secret = words(view, "commerce-developers-once-text")
    assert "whsec_" <> _made = secret
    view |> element("[data-testid=commerce-developers-once-done]") |> render_click()
    at_rest(view)
    refute state(view) =~ secret
    assert words(view, "commerce-developers-hooks-card") =~ host
  end

  test "a call that was lost is on the page with its answer, and is sent again from it", %{
    site: site,
    store: store
  } do
    hook = hook!(store)
    Req.Test.stub(Sending, &Plug.Conn.send_resp(&1, 500, "no"))
    world = %{World.world() | here: :shop, stores: %{shop: store}}
    world |> Catalogue.draft(:mug) |> World.listen()

    due = fn ->
      for call <- MishkaCommerce.webhook_deliveries!(scope(store)),
          do: Ash.Seed.update!(call, %{next_try_at: DateTime.utc_now()}, tenant: site.id)
    end

    run()
    due.()
    waiting = words(opened(site), "commerce-developers-deliveries-card")
    assert waiting =~ "500, again in a minute"

    for _try <- 2..5 do
      due.()
      run()
    end

    view = opened(site)
    assert words(view, "commerce-developers-stat-lost") =~ "1"
    card = words(view, "commerce-developers-deliveries-card")
    assert card =~ "500"
    [%{id: id, state: :lost}] = MishkaCommerce.webhook_deliveries!(scope(store))

    pressed(view, "delivery_body", %{"id" => id})
    assert words(view, "commerce-developers-body-text") =~ "product.created"

    Req.Test.stub(Sending, &Plug.Conn.send_resp(&1, 200, ""))
    pressed(view, "delivery_again", %{"id" => id})
    run()
    at_rest(view)
    assert [%{state: :sent}] = MishkaCommerce.webhook_deliveries!(scope(store))
    assert words(view, "commerce-developers-deliveries-card") =~ "200"

    pressed(view, "hook_switch", %{"id" => hook.id, "on" => false})
    assert [%{on: false}] = MishkaCommerce.webhooks!(scope(store))
    pressed(view, "hook_remove", %{"id" => hook.id})
    agreed(view)
    assert MishkaCommerce.webhooks!(scope(store)) == []
  end

  test "a webhook gets a new secret after a question, and the page shows it once", %{
    site: site,
    store: store
  } do
    hook = hook!(store)
    view = opened(site)
    pressed(view, "hook_renew", %{"id" => hook.id})
    agreed(view)
    secret = words(view, "commerce-developers-once-text")
    assert "whsec_" <> _random = secret
    refute secret == hook.__metadata__.plaintext_secret
    view |> element("[data-testid=commerce-developers-once-done]") |> render_click()
    at_rest(view)
    refute state(view) =~ secret
  end

  test "a webhook that was turned off by itself says so", %{site: site, store: store} do
    Ash.Seed.update!(hook!(store), %{on: false, off_why: :no_answer}, tenant: site.id)
    card = words(opened(site), "commerce-developers-hooks-card")
    assert card =~ "Turned off by itself"
    assert card =~ "the last 20 calls got no answer"
  end

  test "the form of a key offers what its maker holds, and the list says what a key lost", %{
    site: site,
    store: store
  } do
    key = MishkaCommerce.make_api_key!(%{name: "Till", rights: ["orders:read"]}, scope(store))
    Ash.Seed.update!(key, %{made_by_id: Ash.UUID.generate()}, tenant: site.id)
    view = opened(site)
    assert words(view, "commerce-developers-keys-card") =~ "It opens nothing: who made it is gone"

    view |> element("[data-testid=commerce-developers-key-open]") |> render_click()
    at_rest(view)
    form = view |> element("#commerce-developers-key") |> render()
    assert form =~ "Read orders"
    refute form =~ "Read payouts"
  end

  test "each event shows the body it sends, and the page promises no API", %{site: site} do
    view = opened(site)
    view |> element("[data-testid=\"commerce-developers-event-order.paid\"]") |> render_click()
    at_rest(view)

    assert %{"type" => "order.paid"} =
             view |> words("commerce-developers-body-text") |> Jason.decode!()

    assert words(view, "commerce-developers-api") =~ "does not answer an API yet"
  end

  test "another store's rows cannot be pressed here", %{site: site} do
    other = Test.store()
    hook = hook!(other)
    key = MishkaCommerce.make_api_key!(%{name: "Till", rights: ["orders:read"]}, scope(other))
    view = opened(site)
    pressed(view, "hook_switch", %{"id" => hook.id, "on" => false})
    render_click(view, "key_revoke_now", %{"id" => key.id})
    render_click(view, "hook_remove_now", %{"id" => hook.id})
    at_rest(view)
    assert [%{on: true}] = MishkaCommerce.webhooks!(scope(other))
    assert [%{live: true}] = MishkaCommerce.api_keys!([load: [:live]] ++ scope(other))
  end

  test "a master of all stores picks one first", %{conn: conn} do
    {:ok, view, _html} = live(conn, @path)
    at_rest(view)
    refute has_element?(view, "[data-testid=commerce-developers-keys-card]")
    assert has_element?(view, "#commerce-developers-store-pick")
  end
end
