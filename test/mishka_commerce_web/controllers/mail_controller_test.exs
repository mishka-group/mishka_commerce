# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.MailControllerTest do
  @moduledoc """
  What is behind the links of an email: pages of the site, opened by a key alone. A link is followed as a browser follows it, and the page it
  ends on is drawn by the blocks of the site.
  """

  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`),
  # and a block is a module of the node.
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Storefront, only: [furnished: 1, shop_pages: 1, shop_pages: 2]
  import MishkaCommerce.Test.{Parcels, Returns}
  import MishkaCommerce.Test.Sales, only: [now: 2]
  import MishkaCommerce.Test.Stock, only: [stocked: 3]
  import Plug.Conn, only: [get_resp_header: 2]

  alias MishkaCmsCore.Runtime.{HeadCodes, Languages, LiveViewHelpers, PageSource, Translations}
  alias MishkaCmsCore.Runtime.States.WebRunTimeMetaDataState
  alias MishkaCmsCore.Test.Text
  alias MishkaCommerce.Mail
  alias MishkaCommerce.Mail.{Hooks, Letter, LinkPages, Links}
  alias MishkaCommerce.Orders.Placing
  alias MishkaCommerce.Returns.{Delivered, Rules}
  alias MishkaCommerce.Store.Mailboxes
  alias MishkaCommerce.Storefront.{BlockSource, Pages}
  alias MishkaCommerce.Test.{Catalogue, Sales, World}

  @moduletag :store

  setup %{store: store} do
    world = %World{here: :here, stores: %{here: store}} |> furnished() |> shop_pages()
    %{guest: MishkaCmsCore.Test.Admin.build_conn_for_host(), world: world}
  end

  defp placed(world, facts \\ []) do
    {:ok, order} =
      Placing.by_hand(Ash.UUIDv7.generate(), Sales.snapshot(world, facts),
        tenant: World.site_id(world)
      )

    order
  end

  defp key(site, order) do
    {:ok, _letter} = Mail.post(site.id, "shipped", %{once: order.id, order_id: order.id})
    [%{key: key} | _more] = Ash.read!(Letter, tenant: site.id, authorize?: false)
    key
  end

  defp stop_key(site) do
    {:ok, key} =
      Ash.transact(MishkaCommerce.Store.Mailbox, fn ->
        Mailboxes.key("mara@example.com", site.id)
      end)

    key
  end

  defp led(conn, status) do
    assert conn.status == status
    refute conn.resp_body =~ ~r/<(h1|form|main|style)/
    assert ["no-store"] = get_resp_header(conn, "cache-control")
    assert ["no-referrer"] = get_resp_header(conn, "referrer-policy")
    [location] = get_resp_header(conn, "location")
    location
  end

  defp source(location, context), do: asked(location, context).source

  defp asked(location, %{site: site}) do
    %URI{path: path, query: query} = URI.parse(location)
    assert {:ok, %{record: record}, captured} = WebRunTimeMetaDataState.resolve(path, site.name)
    page = Enum.find(Pages.definitions(site), &(&1.extra["record"] == record))
    params = Map.merge(URI.decode_query(query || ""), captured)

    given =
      PageSource.given(%{path: page.path, section: "commerce", language: params["lang"]},
        site_id: site.id,
        extra: page.extra,
        params: params
      )

    assert {:reply, :halt, %{source: source}} = Hooks.Page.Source.call(given)

    %{site: site, page: page, params: params, source: source}
  end

  defp drawn(location, context) do
    %{site: site, page: page, params: params, source: source} = asked(location, context)
    :ok = Translations.put_site(site.id)
    Languages.speak(params["lang"])

    for name <- BlockSource.dependencies(page.template), into: "" do
      %{
        __changed__: nil,
        component_name: name,
        site: site.name,
        language: params["lang"],
        params: params,
        page_source: source
      }
      |> LiveViewHelpers.component()
      |> rendered_to_string()
    end
  end

  test "the page of an order shows it without a word about its buyer", context do
    order = placed(context.world, customer_name: "Mara Kiln")
    old = "/commerce/emails/order/" <> key(context.site, order)
    html = context.guest |> get(old) |> led(302) |> drawn(context)

    assert html =~ order.number
    assert html =~ "Mug"
    refute html =~ "mara@example.com"
    refute html =~ "Mara"
  end

  test "it says where the order is, as the button Track the parcel promises", context do
    order = placed(context.world)
    old = "/commerce/emails/order/" <> key(context.site, order)

    for {facts, said} <- [
          {%{stage: :shipped}, "It is on its way."},
          {%{stage: :delivered}, "It has arrived."},
          {%{state: :ended}, "This order was cancelled."}
        ] do
      Ash.Seed.update!(order, facts)
      assert context.guest |> get(old) |> led(302) |> drawn(context) =~ said
    end
  end

  test "a key of no order, or of another store's, is an address the site does not have",
       context do
    other = MishkaCommerce.Test.open(create_site!())
    theirs = placed(%World{here: :here, stores: %{here: other}})

    for key <- ["nothing", key(other.site, theirs)], kind <- ["order", "pay"] do
      location = context.guest |> get("/commerce/emails/#{kind}/#{key}") |> led(302)
      assert source(location, context) == PageSource.missing()
    end
  end

  test "a page a seller moved is where every link leads, and one that is not shown leads to the shop",
       %{guest: guest, site: site, world: world} do
    key = key(site, placed(world))

    shop_pages(world,
      at: %{"commerce:order_link" => "/:lang/mine/:token"},
      without: ["commerce:pay_link"]
    )

    assert Links.order(key, "en", site.id) =~ "/mine/" <> key
    assert guest |> get("/commerce/emails/order/" <> key) |> led(302) == "/mine/" <> key
    assert guest |> get("/commerce/emails/pay/" <> key) |> led(302) == "/shop"
    assert guest |> post("/commerce/emails/pay/" <> key, %{"way" => "x"}) |> led(303) == "/shop"
  end

  test "the page is kept nowhere, tells nobody where a visitor came from and holds no script of the site",
       %{site: site, world: world} do
    key = key(site, placed(world))

    for kind <- [:order, :pay, :stop, :confirm] do
      path = LinkPages.address(kind, key, "en", site.id)
      policy = "default-src 'self'; form-action 'self'; img-src https:"

      conn =
        %{build_conn(:get, path) | assigns: %{current_site: site}}
        |> Plug.Conn.put_resp_header("content-security-policy", policy)
        |> Hooks.Page.Headers.call()
        |> elem(1)

      assert get_resp_header(conn, "cache-control") == ["no-store"]
      assert get_resp_header(conn, "referrer-policy") == ["no-referrer"]
      assert get_resp_header(conn, "x-robots-tag") == ["noindex, nofollow"]
      [policy] = get_resp_header(conn, "content-security-policy")
      assert policy =~ "form-action 'self' https:;" == (kind == :pay)

      head = %{HeadCodes.given(site.id, path, %{path: path}, "n") | items: [:script]}
      assert {:reply, :halt, %{items: []}} = Hooks.Page.Head.call(head)
      assert {:reply, %{items: [:script]}} = Hooks.Page.Head.call(%{head | path: "/shop"})
    end

    shop = %{build_conn(:get, "/shop") | assigns: %{current_site: site}}
    assert Hooks.Page.Headers.call(shop) == {:reply, shop}
  end

  test "looking at the stop page stops nothing, one press does, and another lets them come again",
       %{guest: guest, site: site} = context do
    old = "/commerce/emails/stop/" <> stop_key(site)

    html = guest |> get(old) |> led(302) |> drawn(context)
    assert html =~ "Stop these emails"
    assert [press] = Regex.run(~r/<form[^>]* action="([^"]+)"/, html, capture: :all_but_first)
    refute Mailboxes.quiet?("mara@example.com", site.id)

    html = guest |> post(press, %{}) |> led(303) |> drawn(context)
    assert Mailboxes.quiet?("mara@example.com", site.id)
    assert html =~ "Send them again"

    guest |> post(press, %{"again" => "yes"}) |> led(303)
    refute Mailboxes.quiet?("mara@example.com", site.id)
  end

  test "the one click of a mail program stops them, and is sent nowhere else", %{
    guest: guest,
    site: site
  } do
    path = "/commerce/emails/stop/" <> stop_key(site)
    assert guest |> post(path, %{"List-Unsubscribe" => "One-Click"}) |> response(200) == ""
    assert Mailboxes.quiet?("mara@example.com", site.id)
  end

  test "a master who is signed in is a reader of the shop like any other", context do
    %{conn: master, site: site, world: world} = context
    path = "/commerce/emails/stop/" <> stop_key(site)

    master |> get(path) |> led(302)
    master |> post(path, %{}) |> led(303)
    assert Mailboxes.quiet?("mara@example.com", site.id)
    master |> post(path, %{"again" => "yes"}) |> led(303)
    refute Mailboxes.quiet?("mara@example.com", site.id)

    pay = "/commerce/emails/pay/" <> key(site, placed(world))
    assert master |> get(pay) |> led(302) =~ "/pay/"
    assert master |> post(pay, %{}) |> led(303)
    assert master |> post("/commerce/back-in-stock/confirm/nobody", %{}) |> led(303)
  end

  describe "something of an order that arrived" do
    setup %{world: world, site: site} do
      world =
        world
        |> World.person(:owner)
        |> Catalogue.live(:mug)
        |> stocked(:mug, 9)
        |> bought(:order, mug: 3)
        |> arrives(:order)

      key = key(site, World.thing(world, :order))
      %{world: world, key: key, piece: hd(now(world, :order).lines).id}
    end

    defp shown(key, context),
      do: context.guest |> get("/commerce/emails/order/" <> key) |> led(302) |> drawn(context)

    defp asks(key, context, facts) do
      context.guest
      |> post("/commerce/emails/return/" <> key, facts)
      |> led(303)
      |> drawn(context)
      |> Text.unmarked()
    end

    test "is sent back by a form with the reasons and the ways of the store", context do
      %{key: key, piece: line, world: world} = context
      html = shown(key, context)
      assert html =~ "Send something back"
      assert html =~ "pieces[#{line}]"
      assert html =~ "I changed my mind"
      refute html =~ "Changed their mind"

      sent = %{"pieces" => %{line => "2"}, "reason" => "faulty", "words" => "It hums."}
      html = asks(key, context, Map.merge(sent, %{"wants" => "another", "way" => "label"}))
      assert html =~ "The shop knows that you want to send something back."
      assert html =~ "2 × "
      assert html =~ "The shop looks at it and writes to you."
      refute html =~ "It hums."

      [return] = Delivered.returns(now(world, :order))
      assert %{state: :asked, asked_by: :buyer, wants: :another, reason: "faulty"} = return
      assert [%{quantity: 2}] = return.lines

      assert asks(key, context, sent) =~ "That did not work."
      assert [_only_one] = Delivered.returns(now(world, :order))
    end

    test "goes on being told, up to the no of the store", %{key: key, world: world} = context do
      world = world |> buyer_asks(:back, :order, mug: 1) |> does_return(:approve, :back)
      assert shown(key, context) =~ "Print the label, put it on the box"

      world
      |> buyer_asks(:other, :order, mug: 2)
      |> does_return(:decline, :other, %{decline_reason: "It was used."})

      html = shown(key, context)
      assert html =~ "The shop does not take it back."
      assert html =~ "It was used."
    end

    test "is not taken without a thing, a reason or an order of the key", context do
      %{key: key, piece: line, world: world} = context

      for sent <- [
            %{},
            %{"pieces" => "x", "reason" => "faulty"},
            %{"pieces" => %{line => "0"}, "reason" => "faulty"},
            %{"pieces" => %{line => "4"}, "reason" => "faulty"},
            %{"pieces" => %{line => "1"}, "reason" => "nothing"},
            %{"pieces" => %{line => "1"}, "reason" => "faulty", "wants" => "gold"},
            %{"pieces" => %{Ash.UUIDv7.generate() => "1"}, "reason" => "faulty"}
          ],
          do: assert(asks(key, context, sent) =~ "That did not work.", inspect(sent))

      assert context.guest |> post("/commerce/emails/return/nobody", %{}) |> response(303)
      assert Delivered.returns(now(world, :order)) == []
    end

    test "is not offered when the days are over", %{key: key, store: store} = context do
      MishkaCommerce.Test.put!(store, Rules.key(:days), 0)
      refute shown(key, context) =~ "Send something back"
    end
  end

  test "a key nobody has reads as one that worked", %{guest: guest} = context do
    html = guest |> post("/commerce/emails/stop/nobody", %{}) |> led(303) |> drawn(context)
    assert html =~ "no more emails like this"
  end

  test "an order with nothing to pay offers no way to pay", context do
    old = "/commerce/emails/pay/" <> key(context.site, placed(context.world))
    refute context.guest |> get(old) |> led(302) |> drawn(context) =~ "<form"
  end

  test "looking at the question of an address says no yes", context do
    old = "/commerce/back-in-stock/confirm/nobody"
    assert context.guest |> get(old) |> led(302) |> drawn(context) =~ "Is this your address?"
    assert context.guest |> post(old, %{}) |> led(303) |> drawn(context) =~ "Thank you."
  end
end
