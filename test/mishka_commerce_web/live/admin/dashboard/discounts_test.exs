# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.DiscountsTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import Ecto.Query, only: [from: 2]
  import MishkaCommerce.Test.Offers, only: [order: 3]

  alias MishkaCmsCore.ErrorsExceptions.NotFoundError
  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.States.SettingsState
  alias MishkaCommerce.Amount
  alias MishkaCommerce.{Events, Offers, Settings, Test}
  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerce.Test.Hooks.Offers, as: Parts
  alias MishkaCommerce.Test.Kinds.SecondCheaper
  alias MishkaCommerce.Test.World

  @moduletag :store
  @path "/admin/dashboard/commerce/discounts"
  @seller ["admin:dashboard:commerce:discount"]
  @both @seller ++ ["admin:dashboard:commerce:customer"]

  defp by(store), do: [tenant: store.site.id, actor: Test.actor(store, @both)]

  defp discount(store, name, facts \\ %{}) do
    code = String.upcase(String.replace(name, " ", ""))
    known = %{name: name, kind: "percent", percent: 10, code: code, once_per_customer: false}
    MishkaCommerce.create_discount!(Map.merge(known, facts), by(store))
  end

  defp sold(store, code) do
    site_id = store.site.id

    {:ok, cart} =
      Offers.Cart.builder(%{
        currency: store.profile.currency,
        delivery: Amount.of(store.profile.currency, 7),
        lines: [%{id: "line", unit: Amount.of(store.profile.currency, 48), quantity: 1}]
      })

    email = "buyer#{System.unique_integer([:positive])}@example.com"
    buyer = MishkaCommerce.create_customer!(%{name: "Buyer", email: email}, by(store))

    {:ok, _order} =
      order(Offers.price(cart, site_id, code: code, visitor: email, address: nil), buyer, cart)
  end

  defp open(conn, path \\ @path) do
    {:ok, view, _html} = live(conn, path)
    at_rest(view)
    view
  end

  defp press(view, testid) do
    view |> element("[data-testid=#{testid}]") |> render_click()
    at_rest(view)
  end

  defp row(view, event, %{id: id}) do
    send(view.pid, {:row_action, event, %{"id" => id}})
    at_rest(view)
  end

  defp fill(view, window, values, how \\ :submit) do
    at_rest(view)
    form = element(view, "##{window} form")

    case how do
      :submit -> render_submit(form, %{"form" => values})
      :change -> render_change(form, %{"form" => values})
    end

    at_rest(view)
  end

  defp undo(view) do
    view |> element("[data-role=gervaz-toast] button", "Undo") |> render_click()
    at_rest(view)
  end

  defp state(store, %{id: id}),
    do: MishkaCommerce.get_discount!(id, [load: [:state]] ++ by(store)).state

  defp now(store, %{id: id}), do: MishkaCommerce.get_discount!(id, by(store))

  defp hears(view, %{id: id, site_id: site_id}) do
    send(view.pid, {:commerce, "discounts", :changed, %{id: id, site_id: site_id}})
    at_rest(view)
  end

  defp queries_of(%{pid: page}, table, fun) do
    test = self()
    ref = make_ref()
    event = MishkaCommerce.Repo.config()[:telemetry_prefix] ++ [:query]

    :telemetry.attach(
      ref,
      event,
      fn _event, _took, %{query: query}, _config ->
        if self() == page and query =~ table, do: send(test, ref)
      end,
      nil
    )

    fun.()
    :telemetry.detach(ref)
    heard(ref, 0)
  end

  defp heard(ref, times) do
    receive do
      ^ref -> heard(ref, times + 1)
    after
      0 -> times
    end
  end

  setup %{site: site} = context do
    Map.merge(context, %{seller: admin_conn(site, @seller)})
  end

  describe "the list" do
    test "of a store has its own, with what they brought, and no store column", %{
      seller: seller,
      store: store
    } do
      discount(store, "Spring")
      discount(store, "Winter", %{start: :draft})
      discount(Test.store(), "Elsewhere")
      sold(store, "SPRING")

      view = open(seller)
      html = render(view)
      assert html =~ "SPRING" and html =~ "WINTER"
      refute html =~ "ELSEWHERE"
      refute has_element?(view, "[data-role=column-title]", "Store")
      assert words(view, "commerce-discounts-head") =~ "1 discount works at the checkout"
      assert words(view, "commerce-discounts-tile-orders") =~ "1"
      assert words(view, "commerce-discounts-tile-sales") =~ "$50.20"
      assert words(view, "commerce-discounts-tile-given") =~ "$4.80"
      assert words(view, "commerce-discounts-brought-rows") =~ "SPRING"
      assert words(view, "commerce-discounts-back") =~ "10.5"
    end

    test "has what runs first and the drafts last, or the order a person picks", %{
      seller: seller,
      store: store
    } do
      later = Date.add(TimeZones.today(store.site.id), 9)
      discount(store, "Spring")
      discount(store, "Autumn", %{start: :later, starts_on: later})
      discount(store, "Winter", %{start: :draft})
      view = open(seller)
      assert in_order(view) == ["SPRING", "AUTUMN", "WINTER"]

      view
      |> element("#commerce-discounts form[phx-change=filter]")
      |> render_change(%{"order" => "newest"})

      at_rest(view)
      assert in_order(view) == ["WINTER", "AUTUMN", "SPRING"]
    end

    defp in_order(view) do
      rows = view |> element("#commerce-discounts") |> render()
      ~r/SPRING|AUTUMN|WINTER/ |> Regex.scan(rows) |> List.flatten() |> Enum.uniq()
    end

    test "names the button that copies a code by what it copies", %{seller: seller, store: store} do
      discount(store, "Spring")
      view = open(seller)
      assert has_element?(view, "#commerce-discounts [role=row] button", "Copy the code")
    end

    test "with nothing in it says so, and draws no empty bars", %{seller: seller} do
      view = open(seller)
      assert words(view, "commerce-discounts-head") =~ "No discount works"
      assert words(view, "commerce-discounts-brought-empty") =~ "No discount was used"
      refute has_element?(view, "[data-testid=commerce-discounts-back]")
    end

    test "of a master has every store's, and no switch of one store", %{conn: conn, store: store} do
      other = Test.store()
      discount(store, "Spring")
      discount(other, "Elsewhere")
      view = open(conn)
      html = render(view)
      assert html =~ "SPRING" and html =~ "ELSEWHERE" and html =~ other.site.name
      assert words(view, "commerce-discounts-head") =~ ~r/All \d+ stores, money in USD/
      refute has_element?(view, "[data-testid=commerce-discounts-free-delivery]")
      assert has_element?(view, "[data-testid=commerce-discounts-free-delivery-each]")
    end

    test "of a master says what is not in the numbers, and never draws it as zero", %{
      conn: conn,
      store: store
    } do
      yen = World.world() |> World.store(:tea, currency: "JPY") |> World.store()
      discount(store, "Spring")
      discount(yen, "Haru")
      sold(store, "SPRING")
      sold(yen, "HARU")
      view = open(conn)

      brought = words(view, "commerce-discounts-brought-rows")
      assert brought =~ "SPRING" and brought =~ store.site.name
      refute brought =~ "HARU"
      assert words(view, "commerce-discounts-unrated") =~ "JPY"
    end

    test "of a master is in dollars, and says so where a store has no rate", %{conn: conn} do
      [rated, unrated] =
        for _store <- 1..2,
            do: World.world() |> World.store(:tea, currency: "JPY") |> World.store()

      MishkaCommerce.show_currency!(%{code: "USD", rate: "0.01"},
        tenant: rated.site.id,
        authorize?: false
      )

      for {store, name} <- [{rated, "Haru"}, {unrated, "Fuyu"}] do
        discount(store, name)
        sold(store, String.upcase(name))
      end

      all = open(conn)
      assert ["$0.50", "$0.05", "×10 back"] = amounts_of(all, "HARU")
      assert ["¥50", "no rate to USD", "¥5", "×10 back"] = amounts_of(all, "FUYU")
    end

    defp amounts_of(view, code) do
      view
      |> render()
      |> LazyHTML.from_document()
      |> LazyHTML.query("#commerce-discounts [role=row]")
      |> Enum.find(&(LazyHTML.text(&1) =~ code))
      |> LazyHTML.query("[role=cell] span.block")
      |> Enum.map(&(&1 |> LazyHTML.text() |> unmarked() |> String.trim()))
      |> Enum.filter(&(&1 =~ ~r/^[$¥×]|USD/u))
    end

    test "says when somebody tries many codes, and so does the Overview", %{
      seller: seller,
      site: site,
      store: store
    } do
      SettingsState.put(site.id, "mishka_commerce.installed", "0.0.1")
      on_exit(fn -> SettingsState.delete(site.id, "mishka_commerce.installed") end)
      owner = admin_conn(site, ["admin:dashboard:commerce:*"])
      refute has_element?(open(seller), "[data-testid=commerce-discounts-guesses]")
      for _wrong <- 1..200, do: Offers.Guesses.watch(store.site.id)

      assert words(open(seller), "commerce-discounts-guesses") =~ "many discount codes"

      assert words(
               open(owner, "/admin/dashboard/commerce"),
               "commerce-overview-needs-codes_tried-guesses"
             ) =~
               "many discount codes"
    end

    test "reads its numbers once for a rush of uses", %{
      seller: seller,
      store: store
    } do
      spring = discount(store, "Spring")
      view = open(seller)
      settled = [:mishka_cms, :live_page, :settled]
      :telemetry.attach(settled, settled, &Test.heard/4, {self(), nil})
      on_exit(fn -> :telemetry.detach(settled) end)

      told = {:commerce, "discounts", :changed, %{id: spring.id, site_id: store.site.id}}
      :sys.suspend(view.pid)
      for _use <- 1..50, do: send(view.pid, told)
      :sys.resume(view.pid)
      at_rest(view)

      assert_received {:telemetry, ^settled, %{changes: 50, reads: 1}, _page}
      refute_received {:telemetry, ^settled, _again, _page}
    end

    test "is not for who holds only orders", %{site: site, store: store} do
      %{id: id} = discount(store, "Spring")
      orders = admin_conn(site, ["admin:dashboard:commerce:order"])

      for path <- [@path, "#{@path}/#{id}"] do
        assert {:error, {kind, %{to: to}}} = live(orders, path)
        assert kind in [:redirect, :live_redirect]
        refute to =~ "discounts"
      end
    end

    test "in yen has no decimals", %{conn: conn} do
      yen = World.world() |> World.store(:tea, currency: "JPY") |> World.store()

      discount =
        discount(yen, "Haru", %{kind: "amount", percent: nil, amount: Amount.of("JPY", 500)})

      view = open(conn, "#{@path}/#{discount.id}")
      assert words(view, "commerce-discount-facts") =~ "¥500"
      refute words(view, "commerce-discount-sums") =~ "."
    end
  end

  describe "the last day" do
    defp calendar(view, selector) do
      view |> element("#commerce-discount-new button" <> selector) |> render_click()
      at_rest(view)
    end

    defp off?(view, day),
      do:
        has_element?(
          view,
          "#commerce-discount-new button[id$='-day-#{Date.to_iso8601(day)}'][disabled]"
        )

    test "cannot be picked before today in the store, nor before the start", %{
      seller: seller,
      store: store
    } do
      zone = World.another_day()

      MishkaCommerce.set_up_store!(
        store.profile,
        %{legal_name: "Tea", address: "1 Quay", time_zone: zone},
        authorize?: false
      )

      today = TimeZones.today(store.site.id)
      view = open(seller)
      press(view, "commerce-discounts-new")
      calendar(view, "[phx-click*='picker_open'][phx-click*='ends_on']")
      refute off?(view, today)
      calendar(view, "[aria-label='Previous month']")
      assert off?(view, today |> Date.beginning_of_month() |> Date.add(-1))

      start = Date.add(today, 40)
      later = %{"start" => "later", "starts_on" => Date.to_iso8601(start)}
      fill(view, "commerce-discount-new", later, :change)
      calendar(view, "[aria-label='Next month']")
      calendar(view, "[aria-label='Next month']")
      assert off?(view, today |> Date.end_of_month() |> Date.add(1))
    end

    test "typed before the start is refused in the words of the page", %{
      seller: seller,
      store: store
    } do
      today = TimeZones.today(store.site.id)
      view = open(seller)
      press(view, "commerce-discounts-new")
      late = %{"ends_on" => today |> Date.add(-9) |> Date.to_iso8601()}
      html = unmarked(fill(view, "commerce-discount-new", late))
      day = Localized.date(today)
      assert html =~ "The end cannot be before the start (#{day})."
      refute html =~ "Ends, empty for no end The end"
      refute html =~ "too early"
    end
  end

  describe "a press" do
    test "on a row pauses, resumes and starts, each with its Undo", %{
      seller: seller,
      store: store
    } do
      spring = discount(store, "Spring")
      later = Date.add(TimeZones.today(store.site.id), 9)
      autumn = discount(store, "Autumn", %{start: :later, starts_on: later})
      view = open(seller)

      assert row(view, "pause", spring) =~ "is paused"
      assert state(store, spring) == :off
      undo(view)
      assert state(store, spring) == :on

      assert row(view, "start", autumn) =~ "works at the checkout now"
      assert state(store, autumn) == :on
      undo(view)
      assert state(store, autumn) == :scheduled
    end

    test "on a discount of another store does nothing", %{seller: seller} do
      other = Test.store()
      theirs = discount(other, "Elsewhere")
      assert row(open(seller), "pause", theirs) =~ "This discount is gone."
      assert state(other, theirs) == :on
    end

    test "on the switch saves it for the store", %{seller: seller, store: store} do
      view = open(seller)
      assert press(view, "commerce-discounts-free-delivery") =~ "takes no code now"
      assert Settings.get(Offers.with_free_delivery_key(), store.site.id) == false
      press(view, "commerce-discounts-free-delivery")
      assert Settings.get(Offers.with_free_delivery_key(), store.site.id) == true
    end
  end

  describe "the form" do
    test "makes a code, and says before what it will do", %{seller: seller, store: store} do
      view = open(seller)
      press(view, "commerce-discounts-new")

      values = %{
        "kind" => "percent",
        "percent" => "20",
        "name" => "Spring",
        "code" => "spring20",
        "start" => "now",
        "together" => "none"
      }

      assert fill(view, "commerce-discount-new", values, :change) =~ "$"
      assert fill(view, "commerce-discount-new", values) =~ "SPRING20"
      assert [%{percent: 20, name: "Spring"}] = MishkaCommerce.list_discounts!(by(store))
      assert render(view) =~ "works at the checkout now"
    end

    test "a wrong amount left behind stops no discount in percent, and is there again after the switch back",
         %{seller: seller, store: store} do
      view = open(seller)
      press(view, "commerce-discounts-new")
      new = "commerce-discount-new"
      fill(view, new, %{"kind" => "amount", "name" => "Spring"}, :change)
      fill(view, new, %{"kind" => "amount", "amount" => "-5"}, :change)
      fill(view, new, %{"kind" => "percent"}, :change)
      fill(view, new, %{"percent" => "20", "name" => ""})
      assert MishkaCommerce.list_discounts!(by(store)) == []
      fill(view, new, %{"kind" => "amount"}, :change)
      assert has_element?(view, "##{new} [name='form[amount]'][value='-5']")
      fill(view, new, %{"kind" => "percent"}, :change)
      fill(view, new, %{"percent" => "20", "name" => "Spring"})

      assert [%{percent: 20, amount: nil}] = MishkaCommerce.list_discounts!(by(store))
    end

    test "says who gets it, for everybody and for one segment", %{seller: seller, store: store} do
      condition = %{"field" => "tag", "op" => "has", "value" => "Studio"}

      %{id: studios} =
        MishkaCommerce.create_segment!(%{name: "Studios", conditions: [condition]}, by(store))

      view = open(seller)
      press(view, "commerce-discounts-new")

      typed = %{
        "kind" => "percent",
        "percent" => "20",
        "code" => "spring20",
        "automatic" => "false"
      }

      says = fn more ->
        unmarked(fill(view, "commerce-discount-new", Map.merge(typed, more), :change))
      end

      assert says.(%{}) =~ "The buyer types SPRING20 at the checkout."
      assert says.(%{"automatic" => "true"}) =~ "Every cart that fits gets it by itself."

      only = %{"segment_id" => studios}
      assert says.(only) =~ "A buyer in Studios types SPRING20 at the checkout."

      assert says.(Map.put(only, "code", "")) =~
               "We make a code nobody can guess, and a buyer in Studios types it at the checkout."

      html = says.(Map.merge(only, %{"automatic" => "true", "first_order_only" => "true"}))
      assert html =~ "Every cart of a buyer in Studios that fits gets it by itself."
      assert html =~ "It counts only on a first order."
      refute html =~ "Every cart that fits gets it by itself"

      club = discount(store, "Club", %{segment_id: studios})
      view = open(seller, "#{@path}/#{club.id}")
      press(view, "commerce-discount-edit-open")
      html = fill(view, "commerce-discount-edit", %{"percent" => "25"}, :change)
      assert unmarked(html) =~ "A buyer in Studios types its code at the checkout."
    end

    test "offers every buyer first, before the segments", %{seller: seller} do
      view = open(seller)
      press(view, "commerce-discounts-new")
      at_rest(view)

      assert view
             |> element("#commerce-discount-new [name='form[segment_id]'] option:first-child")
             |> render() =~ "Every buyer"
    end

    test "asks what is bought before the percent, and counts it with the words of a shop", %{
      seller: seller
    } do
      view = open(seller)
      press(view, "commerce-discounts-new")
      typed = %{"kind" => "buy_x_get_y", "buy_count" => "2", "get_count" => "1"}

      says = fn more ->
        unmarked(fill(view, "commerce-discount-new", Map.merge(typed, more), :change))
      end

      html = says.(%{"percent" => "50"})

      assert html =~
               "Example: buy 2 at $20.00 each and get 1 more at 50% off. All 3 cost $50.00 instead of $60.00."

      assert [["buy_count"], ["get_count"], ["percent"]] =
               Regex.scan(~r/<input[^>]* name="form\[(buy_count|get_count|percent)\]"/, html,
                 capture: :all_but_first
               )

      assert html =~ "Items bought at full price" and html =~ "Items then cheaper"
      assert html =~ "Off the cheaper items only"

      assert says.(%{"percent" => "100"}) =~
               "get 1 more for free. All 3 cost $40.00 instead of $60.00."

      refute says.(%{"percent" => "150"}) =~ "Example: buy"
    end

    test "comes filled in for a segment, of this store alone", %{site: site, store: store} do
      segment = fn store ->
        condition = %{"field" => "tag", "op" => "has", "value" => "Studio"}

        MishkaCommerce.create_segment!(
          %{name: "Studios", conditions: [condition]},
          by(store)
        )
      end

      mine = segment.(store)
      theirs = segment.(Test.store())
      seller = admin_conn(site, @both)

      view = open(seller, "#{@path}?segment=#{mine.id}")
      assert has_element?(view, "#commerce-discount-new form")
      assert has_element?(view, "#commerce-discount-new option[value='#{mine.id}'][selected]")

      for id <- [theirs.id, "nonsense"],
          do:
            refute(
              has_element?(open(seller, "#{@path}?segment=#{id}"), "#commerce-discount-new form")
            )
    end

    test "has the kinds of the plugins that are on", %{seller: seller, store: store} do
      refute render(open(seller)) =~ "commerce-discounts-kind-"
      Test.plug_in(store, SecondCheaper)
      view = open(seller)

      assert has_element?(
               view,
               "[data-testid='commerce-discounts-kind-#{SecondCheaper.info().key}']"
             )
    end
  end

  describe "one discount" do
    test "says its rules, its use and what a cart comes to", %{seller: seller, store: store} do
      spring = discount(store, "Spring", %{limit_total: 5, first_order_only: true})
      sold(store, "SPRING")
      view = open(seller, "#{@path}/#{spring.id}")

      facts = words(view, "commerce-discount-facts")
      assert facts =~ "10%" and facts =~ "A code the buyer types"
      assert facts =~ "Every buyer, on a first order" and facts =~ "Nothing else"
      assert words(view, "commerce-discount-limit") =~ "1 of 5"
      assert words(view, "commerce-discount-best-day") =~ "Best day"
      assert words(view, "commerce-discount-message") =~ "The buyer saves"
      assert words(view, "commerce-discount-history-rows") =~ "Created"
      assert words(view, "commerce-discount-link") =~ "/?code=SPRING"

      usual = words(view, "commerce-discount-total")
      view |> element("[phx-click=try][phx-value-option=big]") |> render_click()
      refute words(view, "commerce-discount-total") == usual
    end

    test "tells its history in the days of the store", %{conn: conn} do
      tokyo = World.world() |> World.store(:tea, time_zone: "Asia/Tokyo") |> World.store()
      spring = discount(tokyo, "Spring")

      MishkaCommerce.Repo.update_all(
        from(e in MishkaCommerce.EventLog, where: e.site_id == ^tokyo.site.id),
        set: [occurred_at: ~U[2026-03-10 20:00:00.000000Z]]
      )

      history = conn |> open("#{@path}/#{spring.id}") |> words("commerce-discount-history-rows")
      assert history =~ Localized.date(~D[2026-03-11])
    end

    test "tells the staff the whole reason it does not count", %{seller: seller, store: store} do
      paused = discount(store, "Spring")
      MishkaCommerce.pause_discount!(paused, by(store))
      view = open(seller, "#{@path}/#{paused.id}")
      assert words(view, "commerce-discount-message") =~ "paused"

      auto = discount(store, "Auto", %{automatic: true, code: nil, start: :draft})
      view = open(seller, "#{@path}/#{auto.id}")
      assert words(view, "commerce-discount-message") =~ "draft"
      refute has_element?(view, "[data-testid=commerce-discount-hand-out]")
    end

    test "is edited with an Undo of the rules", %{seller: seller, store: store} do
      spring = discount(store, "Spring")
      view = open(seller, "#{@path}/#{spring.id}")

      press(view, "commerce-discount-edit-open")

      html = fill(view, "commerce-discount-edit", %{"percent" => "25", "name" => "Spring"})
      assert html =~ "Saved. The next cart gets the new rules."
      assert words(view, "commerce-discount-facts") =~ "25%"
      undo(view)
      assert words(view, "commerce-discount-facts") =~ "10%"
    end

    test "is deleted, and so are its codes, only by the answer to the question", %{
      seller: seller,
      store: store
    } do
      spring = discount(store, "Spring")
      MishkaCommerce.make_discount_codes!(spring, 2, %{prefix: "MAKERS"}, by(store))
      MishkaCommerce.pause_discount!(spring, by(store))
      view = open(seller, "#{@path}/#{spring.id}")

      render_hook(view, "remove", %{})
      render_hook(view, "drop_codes", %{})

      assert [%{removed_at: nil}] = MishkaCommerce.list_discounts!(by(store))
      assert [_one, _other] = MishkaCommerce.discount_codes!(spring.id, by(store))
    end

    test "reads its uses again for news of itself, and not for another's", %{
      seller: seller,
      store: store
    } do
      spring = discount(store, "Spring")
      autumn = discount(store, "Autumn")
      view = open(seller, "#{@path}/#{spring.id}")

      assert queries_of(view, "mishka_commerce_discount_uses", fn -> hears(view, autumn) end) == 0

      assert queries_of(view, ~s(FROM "mishka_commerce_products" AS m0), fn ->
               hears(view, spring)
             end) == 0

      assert queries_of(view, "mishka_commerce_discount_uses", fn -> hears(view, spring) end) > 0
    end

    test "tries its carts again when another automatic discount changes", %{
      seller: seller,
      store: store
    } do
      spring = discount(store, "Spring", %{together: :any})
      view = open(seller, "#{@path}/#{spring.id}")
      alone = words(view, "commerce-discount-total")

      discount(store, "Auto", %{automatic: true, code: nil, percent: 50, together: :any})
      at_rest(view)
      refute words(view, "commerce-discount-total") == alone
    end

    test "is not put back over what somebody changed since", %{seller: seller, store: store} do
      spring = discount(store, "Spring")

      saves = fn facts ->
        MishkaCommerce.update_discount!(now(store, spring), facts, by(store))
      end

      edited = fn percent ->
        view = open(seller, "#{@path}/#{spring.id}")
        press(view, "commerce-discount-edit-open")
        fill(view, "commerce-discount-edit", %{"percent" => percent})
        view
      end

      view = edited.("25")
      saves.(%{cart_from: Amount.of("USD", 50)})
      undo(view)
      assert %{percent: 10, cart_from: from} = now(store, spring)
      assert Amount.plain(from) == "50.00"

      view = edited.("30")
      saves.(%{percent: 35})
      assert undo(view) =~ "Somebody changed it since"
      assert %{percent: 35, cart_from: from} = now(store, spring)
      assert Amount.plain(from) == "50.00"
    end

    test "that somebody paused since its start is not put back to wait", %{
      seller: seller,
      store: store
    } do
      later = Date.add(TimeZones.today(store.site.id), 9)
      autumn = discount(store, "Autumn", %{start: :later, starts_on: later})
      view = open(seller, "#{@path}/#{autumn.id}")
      press(view, "commerce-discount-start")
      MishkaCommerce.pause_discount!(now(store, autumn), by(store))
      assert undo(view) =~ "Somebody changed it since"
      assert %{status: :paused} = now(store, autumn)
    end

    test "is duplicated as a draft", %{seller: seller, store: store} do
      spring = discount(store, "Spring")
      view = open(seller, "#{@path}/#{spring.id}")
      assert press(view, "commerce-discount-duplicate") =~ "Open the copy"
      assert length(MishkaCommerce.list_discounts!(by(store))) == 2
    end

    test "is given another code while it is a draft, with an Undo", %{
      seller: seller,
      store: store
    } do
      draft = discount(store, "Spring", %{start: :draft})
      view = open(seller, "#{@path}/#{draft.id}")
      press(view, "commerce-discount-edit-open")

      assert fill(view, "commerce-discount-edit", %{"new_code" => "no good"}) =~
               "3 to 20 letters and digits"

      fill(view, "commerce-discount-edit", %{"new_code" => "maker"})
      assert has_element?(view, "[data-testid=commerce-discount-code]", "MAKER")
      undo(view)
      assert has_element?(view, "[data-testid=commerce-discount-code]", "SPRING")

      MishkaCommerce.start_discount!(draft, by(store))
      view = open(seller, "#{@path}/#{draft.id}")
      press(view, "commerce-discount-edit-open")
      refute has_element?(view, "#commerce-discount-edit [name='form[new_code]']")
    end

    test "is deleted only once it does not run, and comes back", %{seller: seller, store: store} do
      spring = discount(store, "Spring")
      view = open(seller, "#{@path}/#{spring.id}")
      assert words(view, "commerce-discount-remove-card") =~ "Pause it first."
      assert has_element?(view, "[data-testid=commerce-discount-remove][disabled]")
      assert render_click(view, "ask_remove") =~ "Pause it first."

      press(view, "commerce-discount-pause")
      refute words(view, "commerce-discount-remove-card") =~ "Pause it first."
      press(view, "commerce-discount-remove")
      view |> element("[data-role=gervaz-question] form") |> render_submit(%{})
      at_rest(view)
      assert has_element?(view, "[data-testid=commerce-discount-not-here]")

      undo(view)
      assert has_element?(view, "[data-testid=commerce-discount-page]")
      assert state(store, spring) == :off
    end

    test "makes many single codes, exports them and deletes them", %{
      site: site,
      seller: seller,
      store: store
    } do
      spring = discount(store, "Spring")
      view = open(seller, "#{@path}/#{spring.id}")
      press(view, "commerce-discount-make-codes")
      html = fill(view, "commerce-discount-many", %{"count" => "12", "prefix" => "MAKERS"})
      assert html =~ "codes are made"
      assert words(view, "commerce-discount-codes") =~ "and 9 more"

      file = seller |> get("#{@path}/#{spring.id}/codes") |> response(200)
      assert length(Regex.scan(~r/MAKERS-/, file)) == 12

      orders = admin_conn(site, ["admin:dashboard:commerce:order"])

      assert_raise NotFoundError, fn -> get(orders, "#{@path}/#{spring.id}/codes") end

      press(view, "commerce-discount-drop-codes")
      view |> element("[data-role=gervaz-question] form") |> render_submit(%{})
      assert at_rest(view) =~ "The single codes are deleted."
      refute has_element?(view, "[data-testid=commerce-discount-codes]")
    end

    test "that waits for a job to make its codes says so, and has no file yet", %{
      seller: seller,
      store: store
    } do
      spring = discount(store, "Spring")
      view = open(seller, "#{@path}/#{spring.id}")
      press(view, "commerce-discount-make-codes")
      html = fill(view, "commerce-discount-many", %{"count" => "501", "prefix" => "MAKERS"})
      assert unmarked(html) =~ "501 codes are being made"
      assert words(view, "commerce-discount-codes-waiting") == "1 more is being made."
      refute has_element?(view, "[data-testid=commerce-discount-export-codes]")
      assert_raise NotFoundError, fn -> get(seller, "#{@path}/#{spring.id}/codes") end

      AshOban.Test.schedule_and_run_triggers({Offers.Discount, :make_rest}, actor: nil)
      at_rest(view)
      refute has_element?(view, "[data-testid=commerce-discount-codes-waiting]")
      assert has_element?(view, "[data-testid=commerce-discount-export-codes]")
    end

    test "of another store, deleted or made up is not here", %{seller: seller} do
      theirs = discount(Test.store(), "Elsewhere")

      for id <- [theirs.id, Ash.UUID.generate(), "nonsense"] do
        view = open(seller, "#{@path}/#{id}")
        assert has_element?(view, "[data-testid=commerce-discount-not-here]")
        refute render(view) =~ "ELSEWHERE"
      end
    end

    test "is changed by a master on All stores in its own store", %{conn: conn} do
      other = Test.store()
      theirs = discount(other, "Elsewhere")
      view = open(conn, "#{@path}/#{theirs.id}")
      assert render(view) =~ other.site.name
      press(view, "commerce-discount-pause")
      assert state(other, theirs) == :off
    end

    test "names its segment, and links it for who may see buyers", %{
      site: site,
      seller: seller,
      store: store
    } do
      condition = %{"field" => "tag", "op" => "has", "value" => "Studio"}

      segment =
        MishkaCommerce.create_segment!(%{name: "Studios", conditions: [condition]}, by(store))

      club = discount(store, "Club", %{segment_id: segment.id})
      link = "a[href$='segments?seg=#{segment.id}']"

      view = open(seller, "#{@path}/#{club.id}")
      assert words(view, "commerce-discount-segment") =~ "Studios"
      refute has_element?(view, link)
      assert has_element?(open(admin_conn(site, @both), "#{@path}/#{club.id}"), link)
    end

    test "has a plugin's part in each place", %{seller: seller, store: store} do
      spring = discount(store, "Spring")
      refute render(open(seller, "#{@path}/#{spring.id}")) =~ "Part of"
      Enum.each(Parts.all(), &Test.plug_in(store, &1))
      html = render(open(seller, "#{@path}/#{spring.id}"))

      for place <- [Events.discount_actions(), Events.discount_side()],
          do: assert(html =~ "Part of test.#{String.replace(place, ":", "_")} for #{spring.id}")
    end

    test "runs what a plugin's button in the head handles", %{seller: seller, store: store} do
      spring = discount(store, "Spring")
      Test.plug_in(store, MishkaCommerce.Test.Hooks.DiscountAction)
      view = open(seller, "#{@path}/#{spring.id}")

      view |> element("[data-testid='commerce-part-test.discount_action']") |> render_click()
      assert render(view) =~ "Printed #{spring.id}"
    end
  end
end
