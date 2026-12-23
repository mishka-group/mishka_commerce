# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.SampleOrdersTest do
  @moduledoc """
  Walks the orders of the sample stores (`MishkaCommerce.Hooks.Seed`) as a seller: what a page offers there works, or says in words
  a seller understands why not. The other tests make their own stores, so they never meet what a sample store has: providers whose keys
  are no keys, payments nobody opened, orders in every state.

  A press is taken back by a savepoint, so each one meets the order as it was seeded.
  """

  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Pay, only: [by_hand?: 0]

  require Ash.Query

  alias MishkaCmsCore.Runtime.States.SettingsState
  alias MishkaCmsCore.Test.Factory
  alias MishkaCommerce.Catalogue.Variant
  alias MishkaCommerce.Hooks.Seed
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.{Stock, Test}
  alias MishkaCommerceWeb.PackingSlipController

  @moduletag timeout: 600_000
  @path "/admin/dashboard/commerce/orders"
  @presses ~w(next hold cancel banner-release banner-risk_fine banner-ask_too_much banner-payment_link banner-ask_go_on
              banner-ask_came banner-ask_cancel give-back risk-fine)
  @home %{
    "localhost" => %{
      "country" => "US",
      "postcode" => "97205",
      "city" => "Portland",
      "region" => "OR"
    },
    "site-a" => %{"country" => "JP", "postcode" => "604-8005", "city" => "Kyoto"},
    "site-b" => %{"country" => "AE", "city" => "Dubai"}
  }
  @not_for_people ~r/_id\b|\bfield\b|\w+_minor|Ash\.|Elixir|%\{|\bnil\b|does not take|could not be saved/

  setup %{site: home} do
    settings = SettingsState.snapshot()
    on_exit(fn -> SettingsState.restore(settings) end)
    MishkaPay.Test.stub_http(&refused/1)

    others =
      for name <- ["site-a", "site-b"], do: Test.store(name: name, host: "#{name}.localhost").site

    Test.open(home)
    sites = [home | others]
    for %{id: id} <- sites, do: seed(id)
    %{sites: sites}
  end

  defp refused(conn) do
    conn
    |> Plug.Conn.put_status(401)
    |> Req.Test.json(%{
      "error" => %{"type" => "invalid_request_error", "message" => "Invalid API Key provided"}
    })
  end

  defp seed(site_id) do
    Factory.create_media!(site_id: site_id, type: :images)

    {:reply, %{reports: [report]}} =
      Seed.call(%{
        key: "mishka_commerce",
        part: "samples",
        site_id: site_id,
        size: :normal,
        progress: fn _line -> :ok end,
        reports: []
      })

    refute is_map_key(report, :error)
  end

  defp orders(%{id: site_id}),
    do: Ash.read!(Order, tenant: site_id, authorize?: false, load: :lines, page: false)

  defp undone(run) do
    savepoint("SAVEPOINT a_press")
    said = run.()
    savepoint("ROLLBACK TO SAVEPOINT a_press")
    said
  end

  defp savepoint(sql) do
    repo = Application.fetch_env!(:mishka_cms_core, :repo)
    repo.query!(sql, [], sandbox_subtransaction: false)
  end

  defp page(conn, path) do
    {:ok, view, _html} = live(conn, path)
    at_rest(view)
    view
  end

  defp close(%{pid: pid, proxy: {_ref, _topic, browser}}) do
    watch = Process.monitor(pid)
    GenServer.stop(browser)
    assert_receive {:DOWN, ^watch, :process, _pid, _reason}
  end

  defp button(name), do: "[data-testid=commerce-order-#{name}]"

  defp said(view) do
    view
    |> render()
    |> LazyHTML.from_document()
    |> LazyHTML.query("[data-role=gervaz-toast-text]")
    |> Enum.map_join(" ", &LazyHTML.text/1)
    |> unmarked()
  end

  defp agreed(view) do
    for role <- ["admin-question", "gervaz-question"],
        has_element?(view, "[data-role=#{role}] form") do
      form = element(view, "[data-role=#{role}] form")
      render_submit(form, if(role == "admin-question", do: %{"reason" => "A test"}, else: %{}))
      at_rest(view)
    end
  end

  defp pressed(view, name) do
    view |> element(button(name)) |> render_click()
    at_rest(view)
    agreed(view)

    %{
      words: said(view),
      link: has_element?(view, button("link")),
      too_much: render(view) =~ "does not need"
    }
  end

  defp shape(order, name) do
    pickup? = order.delivery != nil and order.delivery["kind"] == "pickup"

    {name, order.site_id, order.payment_way, order.payment_state, order.stage, order.state,
     order.held_for, order.risk, order.disputed, pickup?}
  end

  test "every button an order offers works, or says why in a seller's words", context do
    %{conn: conn, sites: sites} = context

    presses =
      for site <- sites, order <- orders(site) do
        view = page(conn, "#{@path}/#{order.id}")
        there = Enum.filter(@presses, &has_element?(view, button(&1)))
        close(view)
        for name <- there, do: {order, name}
      end

    tried =
      for {order, name} <-
            presses |> List.flatten() |> Enum.uniq_by(fn {order, name} -> shape(order, name) end) do
        undone(fn ->
          view = page(conn, "#{@path}/#{order.id}")
          answer = pressed(view, name)
          close(view)
          {order.number, name, answer}
        end)
      end

    silent = for {number, name, %{words: "", link: false}} <- tried, do: {number, name}

    odd =
      for {number, name, %{words: words}} <- tried,
          words =~ @not_for_people,
          do: {number, name, words}

    came = for {number, "banner-ask_came", %{words: words}} <- tried, do: {number, words}
    unwanted = for {number, "banner-ask_came", %{too_much: true}} <- tried, do: number

    assert silent == []
    assert odd == []
    assert unwanted == [], "money of the order itself is called too much"

    assert (came != [] or not by_hand?()) and
             Enum.all?(came, fn {_number, words} -> words =~ "paid" end),
           inspect(came)

    assert tried |> MapSet.new(&elem(&1, 1)) |> MapSet.size() > 5
  end

  test "each packing slip an order offers opens", %{conn: conn, sites: sites} do
    for site <- sites, order <- orders(site), Enum.any?(order.lines, & &1.delivered) do
      assert conn |> get(PackingSlipController.path([order.id])) |> html_response(200) =~
               order.number
    end
  end

  test "a new order is made in each store by each way to pay it offers", context do
    %{conn: conn, sites: sites} = context

    for %{id: site_id} = site <- sites do
      form = %{
        "site_id" => site_id,
        "variant_id" => on_the_shelf(site_id).id,
        "quantity" => "1",
        "send" => "handed",
        "name" => "Mara Voss",
        "email" => "mara@example.com",
        "pay" => "later"
      }

      before = length(orders(site))
      {refused, ways} = make(conn, form)
      assert refused =~ "The tax could not be worked out"
      assert refused =~ "Or choose “No tax on this order” under Tax"
      assert refused =~ "Stripe, with its test keys, says:"
      refute refused =~ @not_for_people
      assert length(orders(site)) == before
      assert "later" in ways

      for way <- ways do
        undone(fn ->
          {said, _ways} = make(conn, Map.merge(form, %{"tax" => "none", "pay" => way}))
          assert {way, length(orders(site)), said =~ "is created in"} == {way, before + 1, true}
          refute said =~ @not_for_people
        end)
      end

      {said, _ways} =
        make(
          conn,
          form
          |> Map.merge(@home[site.name])
          |> Map.merge(%{"send" => "sent", "line1" => "1 Main Street"})
          |> Map.put("tax", "none")
        )

      assert {site.name, said =~ "is created in"} == {site.name, true}, said
    end
  end

  defp on_the_shelf(site_id) do
    all = Variant |> Ash.Query.load(:product) |> Ash.read!(tenant: site_id, authorize?: false)

    sold =
      for %{active: true, price_minor: minor, product: %{status: :live}} = variant
          when is_integer(minor) <- all,
          do: variant

    free = Stock.free(Enum.map(sold, & &1.id), site_id)
    Enum.find(sold, &(free[&1.id] > 1))
  end

  defp make(conn, form) do
    view = page(conn, @path)
    view |> element("[data-testid=commerce-orders-new]") |> render_click()
    at_rest(view)
    store = "#commerce-order-new [phx-hook$=SearchSelect][id*=site_id]"
    picked = %{"filter" => "site_id", "id" => form["site_id"]}
    view |> element(store) |> render_hook("relation_select", picked)
    at_rest(view)
    view |> element("#commerce-order-new form") |> render_submit(%{"form" => form})
    at_rest(view)

    page = view |> render() |> LazyHTML.from_document()
    close(view)

    said =
      page
      |> LazyHTML.query("#commerce-order-new, [data-role=gervaz-toast-text]")
      |> Enum.map_join(" ", &LazyHTML.text/1)
      |> unmarked()

    ways =
      page
      |> LazyHTML.query("#commerce-order-new select[name='form[pay]'] option")
      |> LazyHTML.attribute("value")
      |> Enum.reject(&(&1 == ""))

    {said, ways}
  end
end
