# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.PaymentsTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import ExUnit.CaptureLog
  import MishkaCommerce.Test.Pay, only: [made_up: 2]

  alias MishkaCommerce.Pay.{Payment, Tenant}
  alias MishkaCommerce.{Repo, Settings, Test, Topics}
  alias MishkaCommerce.Test.{Bank, Hooks, Shop}
  alias MishkaPay.Test, as: PayTest

  @moduletag :store
  @path "/admin/dashboard/commerce/payments"
  @bookkeeper ["admin:dashboard:commerce:payment"]
  @keeper ["admin:dashboard:commerce:refund" | @bookkeeper]

  defp opened(site, path \\ @path, names \\ @keeper) do
    {:ok, view, _html} = live(admin_conn(site, names), path)
    at_rest(view)
    view
  end

  defp row(view, event, params) do
    send(view.pid, {:row_action, event, params})
    at_rest(view)
  end

  defp scope(%{site: site} = store), do: [tenant: site.id, actor: Test.actor(store, @keeper)]

  defp connected!(store, mode \\ :test, more \\ %{}) do
    keys = %{test_keys: made_up("stripe", :test), live_keys: made_up("stripe", :live)}

    %{provider: "stripe", mode: mode}
    |> Map.merge(keys)
    |> Map.merge(more)
    |> MishkaCommerce.connect_provider!(scope(store))
  end

  defp payment!(%{site: site}, facts) do
    facts =
      Map.merge(
        %{
          site_id: site.id,
          tenant: Tenant.name(site.id, :live),
          provider: "stripe",
          provider_id: "pi_#{System.unique_integer([:positive])}",
          key_set: :live,
          way: "card",
          status: :paid,
          amount: Decimal.new("64.00"),
          amount_captured: Decimal.new("64.00"),
          currency: "USD",
          fee_minor: 200,
          order_id: Ecto.UUID.generate(),
          needs: nil,
          synced_at: DateTime.utc_now(),
          provider_created_at: DateTime.utc_now(),
          drive_at: nil
        },
        facts
      )

    Ash.Seed.seed!(Payment, facts, tenant: site.id)
  end

  defp yes(view) do
    view |> element("[data-role=gervaz-question] form") |> render_submit()
    at_rest(view)
  end

  test "every installed provider is there, and a store with none is told nobody can buy", %{
    site: site
  } do
    view = opened(site)
    card = words(view, "commerce-payments-providers-card")
    assert card =~ "Stripe"
    assert card =~ "PayPal"
    assert card =~ "Not connected"
    assert words(view, "commerce-payments-step-none") =~ "nobody can buy"
    refute has_element?(view, "[data-testid=commerce-payments-needs-card]")
  end

  test "a provider is connected in test mode, and its keys are nowhere on the way", %{
    site: site,
    store: store
  } do
    %{"secret_key" => secret, "webhook_secret" => webhook} = keys = made_up("stripe", :test)
    planted = [secret, webhook]
    view = opened(site)

    said =
      capture_log(fn ->
        view |> element("[data-testid=commerce-payments-connect-open]") |> render_click()
        at_rest(view)
        form = element(view, "#commerce-payments-connect form")
        render_change(form, %{"form" => %{"provider" => "stripe", "mode" => "test"}})
        {seen, sealed} = Map.split(keys, ["publishable_key"])
        boxes = Map.put(seen, "password_fields", sealed)
        typed = %{"form" => %{"provider" => "stripe", "mode" => "test", "test_keys" => boxes}}
        changed = render_change(form, typed)
        for key <- planted, do: refute(changed =~ key)
        saved = render_submit(form, typed)
        if is_binary(saved), do: for(key <- planted, do: refute(saved =~ key))
      end)

    assert_redirect(view, @path <> "/stripe")
    assert %{mode: :test, state: :on} = MishkaCommerce.pay_connection!("stripe", scope(store))

    page = opened(site, @path <> "/stripe")
    page |> element("[data-testid=commerce-provider-keys-open]") |> render_click()
    at_rest(page)

    for key <- planted do
      refute said =~ key
      refute render(page) =~ key

      refute inspect(:sys.get_state(page.pid), limit: :infinity, printable_limit: :infinity) =~
               key

      for table <- ["mishka_commerce_event_logs", "oban_jobs"], do: refute(rows(table) =~ key)
    end
  end

  test "live keys typed before the test keys were chosen stop no connection, and are not saved",
       %{
         site: site,
         store: store
       } do
    view = opened(site)
    view |> element("[data-testid=commerce-payments-connect-open]") |> render_click()
    at_rest(view)
    form = element(view, "#commerce-payments-connect form")
    keys = made_up("stripe", :test)
    {seen, sealed} = Map.split(keys, ["publishable_key"])
    boxes = Map.put(seen, "password_fields", sealed)
    typed = &%{"form" => Map.merge(%{"provider" => "stripe", "mode" => &1}, &2)}
    render_change(form, typed.("live", %{}))
    render_change(form, typed.("live", %{"live_keys" => boxes}))
    render_change(form, typed.("test", %{}))
    render_submit(form, typed.("test", %{"test_keys" => boxes}))
    assert_redirect(view, @path <> "/stripe")
    connection = MishkaCommerce.pay_connection!("stripe", scope(store))
    assert %{mode: :test, state: :on} = connection
    assert connection.live_keys == %{}
  end

  defp rows(table) do
    %{rows: rows} = Repo.query!("SELECT row_to_json(t)::text FROM #{table} t", [])
    Enum.map_join(rows, "\n", &hd/1)
  end

  test "the figures are of real money alone, and say why some failed", %{site: site, store: store} do
    connected!(store, :live)
    payment!(store, %{})
    payment!(store, %{status: :failed, failure_code: "insufficient_funds", amount_captured: nil})
    payment!(store, %{key_set: :test, tenant: Tenant.name(site.id, :test)})

    view = opened(site)
    assert words(view, "commerce-payments-stat-paid") =~ "$64.00"
    assert words(view, "commerce-payments-stat-through") =~ "50%"
    assert words(view, "commerce-payments-stat-fees") =~ "$2.00"
    assert words(view, "commerce-payments-failed-no_money") =~ "1"
  end

  test "money with no order waits for a person, who gives it back after a question", %{
    site: site,
    store: store
  } do
    connected!(store, :live)
    waits = payment!(store, %{order_id: nil, needs: :superseded})
    PayTest.stub_http(&Plug.Conn.send_resp(&1, 500, "down"))

    view = opened(site)
    assert words(view, "commerce-payments-needs-card") =~ "paid the older one"
    row(view, "payment_give_back", %{"id" => waits.id})
    assert unmarked(render(view)) =~ "Give $64.00 back?"
    refute MishkaCommerce.payment!(waits.id, scope(store)).given_back_at
    yes(view)
    assert MishkaCommerce.payment!(waits.id, scope(store)).given_back_at

    another = opened(site)

    for page <- [view, another] do
      assert words(page, "commerce-payments-needs-card") =~ "Giving back"
      refute has_element?(page, "[data-testid=commerce-payments-needs-card] button", "Accept")
    end

    waits.id |> MishkaCommerce.payment!(scope(store)) |> Shop.drive()

    for page <- [view, another, opened(site)] do
      at_rest(page)
      said = words(page, "commerce-payments-needs-card")
      assert said =~ "It is asked again by itself."
      assert said =~ "Try again"
      refute has_element?(page, "[data-testid=commerce-payments-needs-card] button", "Accept")
    end

    row(view, "payment_give_back_again", %{"id" => waits.id})
    assert words(another |> tap(&at_rest/1), "commerce-payments-needs-card") =~ "Giving back"
  end

  test "who may not give money back is told so, and sees no button for it", %{
    site: site,
    store: store
  } do
    connected!(store, :live)
    waits = payment!(store, %{order_id: nil, needs: :superseded})
    view = opened(site, @path, @bookkeeper)

    refute has_element?(view, "[data-testid=commerce-payments-needs-card] button", "Give")
    assert has_element?(view, "[data-testid=commerce-payments-needs-no-refund]")
    render_hook(view, "payment_give_back_now", %{"id" => waits.id})
    refute MishkaCommerce.payment!(waits.id, scope(store)).given_back_at
  end

  test "another store's payment is out of reach, by its id too", %{site: site} do
    other = Test.store()
    waits = payment!(other, %{order_id: nil, needs: :superseded})
    view = opened(site)
    row(view, "payment_accept", %{"id" => waits.id})
    render_hook(view, "payment_accept_now", %{"id" => waits.id})
    render_hook(view, "payment_give_back_now", %{"id" => waits.id})

    assert %{accepted_at: nil, given_back_at: nil} =
             MishkaCommerce.payment!(waits.id, scope(other))
  end

  test "a way to pay is switched off and moved, and the payment step follows", %{
    site: site,
    store: store
  } do
    connected!(store)

    MishkaCommerce.connect_provider!(
      %{provider: "paypal", mode: :test, test_keys: paypal()},
      scope(store)
    )

    view = opened(site)
    [first, second | _more] = MishkaCommerce.pay_ways!(scope(store))

    row(view, "move", %{"id" => second.id, "to" => 0})
    assert order(store) == [second.id, first.id]
    assert has_element?(view, "[data-role=gervaz-toast]", "moved up.")
    undo(view)
    assert order(store) == [first.id, second.id]

    row(view, "way_switch", %{"id" => first.id, "on" => false})
    refute MishkaCommerce.pay_way!(first.id, scope(store)).offered
    undo(view)
    assert MishkaCommerce.pay_way!(first.id, scope(store)).offered
  end

  test "ten changes in a row are shown by two reads, not ten", %{site: site, store: store} do
    connected!(store)
    view = opened(site)
    me = self()
    page = view.pid

    handler = fn _event, _measured, %{query: query}, _config ->
      if self() == page and query =~ "mishka_commerce_payments" and query =~ "GROUP BY",
        do: send(me, :read)
    end

    :telemetry.attach(page, [:mishka_commerce, :repo, :query], handler, nil)
    for _n <- 1..10, do: Topics.tell("payments", :changed, Ecto.UUID.generate(), site.id)
    at_rest(view)
    :telemetry.detach(page)

    # The page and each of its two tables read the report once.
    assert reads() in 1..6
  end

  defp reads do
    receive do
      :read -> 1 + reads()
    after
      0 -> 0
    end
  end

  test "an Undo leaves what somebody changed again since", %{site: site, store: store} do
    connected!(store)
    view = opened(site)
    [way | _more] = MishkaCommerce.pay_ways!(scope(store))
    row(view, "way_switch", %{"id" => way.id, "on" => false})

    way.id
    |> MishkaCommerce.pay_way!(scope(store))
    |> MishkaCommerce.offer_pay_way!(scope(store))

    undo(view)
    assert has_element?(view, "[data-role=gervaz-toast]", "Somebody changed this since")
    assert MishkaCommerce.pay_way!(way.id, scope(store)).offered
  end

  defp order(store),
    do: scope(store) |> MishkaCommerce.pay_ways!() |> Enum.take(2) |> Enum.map(& &1.id)

  defp undo(view) do
    view |> element("[phx-click=gervaz_toast_undo]") |> render_click()
    at_rest(view)
  end

  defp paypal,
    do: %{
      "publishable_key" => "a-sample",
      "secret_key" => "a-sample",
      "webhook_secret" => "a-sample"
    }

  test "a rule of the money is a switch of the store", %{site: site} do
    view = opened(site)
    before = Settings.get("commerce.pay.keep_card", site.id)
    view |> element("[data-testid=commerce-payments-keep-card]") |> render_click()
    at_rest(view)
    refute Settings.get("commerce.pay.keep_card", site.id) == before
    undo(view)
    assert Settings.get("commerce.pay.keep_card", site.id) == before
  end

  test "test mode cannot be taken for live, and going live is asked first", %{
    site: site,
    store: store
  } do
    connected!(store)
    view = opened(site, @path <> "/stripe")
    assert words(view, "commerce-provider-state") =~ "Test"
    assert words(view, "commerce-provider-test-line") =~ "no real money moves"

    view |> element("[data-testid=commerce-provider-mode-live]") |> render_click()
    assert unmarked(render(view)) =~ "Take real money through Stripe?"
    assert %{mode: :test} = MishkaCommerce.pay_connection!("stripe", scope(store))
    yes(view)
    assert %{mode: :live} = MishkaCommerce.pay_connection!("stripe", scope(store))
    refute has_element?(view, "[data-testid=commerce-provider-test-line]")
  end

  test "what is missing is said in plain words, and the check says which key is wrong", %{
    site: site,
    store: store
  } do
    connected!(store, :test, %{test_keys: Map.delete(made_up("stripe", :test), "webhook_secret")})
    PayTest.stub_http(&Plug.Conn.send_resp(&1, 401, ~s({"error":{"message":"PROVIDER WORDS"}})))
    view = opened(site, @path <> "/stripe")
    assert words(view, "commerce-provider-missing-0") =~ "paste the webhook secret"
    assert words(view, "commerce-provider-address") =~ "/webhooks/commerce/stripe/"

    view |> element("[data-testid=commerce-provider-check]") |> render_click()
    at_rest(view)
    assert words(view, "commerce-provider-checked-keys_accepted") =~ "did not accept them"
    refute render(view) =~ "PROVIDER WORDS"
  end

  test "a provider is disconnected after a question, and connected again with its keys", %{
    site: site,
    store: store
  } do
    connected!(store)
    view = opened(site, @path <> "/stripe")
    view |> element("[data-testid=commerce-provider-disconnect]") |> render_click()
    yes(view)
    assert %{state: :off} = MishkaCommerce.pay_connection!("stripe", scope(store))
    assert words(view, "commerce-provider-off") =~ "disconnected"

    view |> element("[data-testid=commerce-provider-connect-open]") |> render_click()
    at_rest(view)
    assert %{state: :on} = MishkaCommerce.pay_connection!("stripe", scope(store))
  end

  test "a master who picked a store sees which stores use the provider, its admin does not", %{
    conn: conn,
    site: site,
    store: store
  } do
    connected!(store)
    other = Test.store()
    connected!(other)
    {:ok, picker, _html} = live(conn, @path)
    send(picker.pid, {:store_picked, site.id})
    assert_redirect(picker, @path)

    {:ok, view, _html} = live(conn, @path <> "/stripe")
    assert has_element?(view, "[data-testid=commerce-provider-used-by-#{other.site.id}]")
    refute render(opened(site, @path <> "/stripe")) =~ "commerce-provider-used-by-"
  end

  test "a plugin's card stands beside a provider", %{site: site, store: store} do
    connected!(store)
    refute has_element?(opened(site, @path <> "/stripe"), "[data-testid='test.provider_side']")
    Test.plug_in(store, Hooks.ProviderSide)
    assert words(opened(site, @path <> "/stripe"), "test.provider_side") =~ "about stripe"
  end

  if Code.ensure_loaded?(Bank) do
    test "a plugin's way to pay stands among the others, and at the payment step", %{
      site: site,
      store: store
    } do
      Test.plug_in(store, Hooks.PayByInvoice)
      MishkaCommerce.connect_provider!(%{provider: "offline"}, scope(store))
      view = opened(site)
      assert words(view, "commerce-payments-ways-card") =~ "Pay by invoice"

      assert words(view, "commerce-payments-ways-card") =~
               ~r/Way to pay ?Of the payments ?Go through/

      assert words(view, "commerce-payments-step") =~ "Pay by invoice"
    end
  end

  test "a provider nobody installed is not here", %{site: site} do
    view = opened(site, @path <> "/nobody")
    assert has_element?(view, "[data-testid=commerce-provider-not-here]")
  end

  test "a master on All stores picks one first, and a packer opens none of the pages", %{
    conn: conn,
    site: site
  } do
    for {path, pick} <- [
          {@path, "commerce-payments-store-pick"},
          {@path <> "/stripe", "commerce-provider-store-pick"},
          {"/admin/dashboard/commerce/tax", "commerce-tax-store-pick"}
        ] do
      {:ok, view, _html} = live(conn, path)
      assert has_element?(view, "[data-testid=#{pick}]")

      assert {:error, {:redirect, _elsewhere}} =
               live(admin_conn(site, ["admin:dashboard:commerce:order"]), path)
    end
  end
end
