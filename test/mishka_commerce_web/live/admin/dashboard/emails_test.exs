# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.EmailsTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.{Mail, Sales}
  import MishkaCommerce.Test.World, only: [speaks: 2]

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Mail, as: Mailer
  alias MishkaCmsCore.Settings, as: CoreSettings
  alias MishkaCmsCore.Test.Admin
  alias MishkaCommerce.Mail.{Domains, Kind, Templates, Words}
  alias MishkaCommerce.Settings
  alias MishkaCommerce.Test.World
  alias MishkaCommerceWeb.Shared.StoreName

  @moduletag store: :shop
  @path "/admin/dashboard/commerce/emails"
  @keeper ["admin:dashboard:commerce:storefront"]
  @packer ["admin:dashboard:commerce:order"]

  setup %{store: store, site: site} do
    %{
      world: %{World.world() | here: :shop, stores: %{shop: store}},
      keeper: admin_conn(site, @keeper)
    }
  end

  defp open(conn) do
    {:ok, view, _html} = live(conn, @path)
    at_rest(view)
    view
  end

  defp flip(view, email, on?) do
    send(view.pid, {:row_action, "switch", %{"id" => email, "on" => on?}})
    at_rest(view)
  end

  defp press(view, testid) do
    view |> element("[data-testid=#{testid}]") |> render_click()
    at_rest(view)
  end

  defp save(view, window, values) do
    view |> element("##{window} form") |> render_submit(%{"form" => values})
    at_rest(view)
  end

  defp undo(view) do
    view |> element("[data-role=gervaz-toast]:last-child button", "Undo") |> render_click()
    at_rest(view)
  end

  defp on?(site, email), do: match?(%{on: true}, Templates.of(email, site.id))
  defp subject(view), do: words(view, "commerce-emails-mail-subject")

  test "only who keeps the storefront opens it", %{site: site} do
    assert {:error, {:redirect, _elsewhere}} = live(admin_conn(site, @packer), @path)
  end

  test "a press on an email shows it, with a sample and nothing of a buyer", %{
    keeper: keeper,
    world: world
  } do
    world |> sold(:mug, email: "mara@example.com", customer_name: "Mara Okafor") |> mails_go()
    view = open(keeper)

    assert subject(view) =~ "Thank you for your order"
    press(view, "commerce-email-refund")
    assert subject(view) =~ "Your refund is sent"
    refute render(view) =~ "mara@example.com"
    refute render(view) =~ "Okafor"
  end

  test "an email is switched off and on, and one of the order only after a question", %{
    keeper: keeper,
    site: site
  } do
    view = open(keeper)

    flip(view, "shipped", false)
    refute on?(site, "shipped")
    assert toasts(view) =~ "is not sent any more"
    undo(view)
    assert on?(site, "shipped")

    flip(view, "confirm", false)
    assert Templates.of("confirm", site.id) == nil
    assert render(view) =~ "Buyers expect this email"
    view |> element("[data-role=gervaz-question] form") |> render_submit()
    at_rest(view)
    refute on?(site, "confirm")
  end

  test "a text is written with the email beside it, a wrong word is refused, and ours comes back",
       %{keeper: keeper, site: site} do
    view = open(keeper)
    press(view, "commerce-emails-change")

    view
    |> element("#commerce-emails-text form")
    |> render_change(%{"form" => %{"heading" => "Hello {name}", "text" => "It is yours."}})

    assert words(view, "commerce-emails-typed-subject") =~ "Hello Mara"

    save(view, "commerce-emails-text", %{"heading" => "Thanks", "text" => "For {nmae}."})
    form = view |> element("#commerce-emails-text form") |> render() |> unmarked()
    assert form =~ "{nmae} is not a word this email knows"
    assert Templates.of("confirm", site.id) == nil

    save(view, "commerce-emails-text", %{"heading" => "Thanks", "text" => "We pack it, {name}."})
    assert subject(view) =~ "Thanks"
    assert [%{source: :own}] = [written(site)]
    assert words(view, "commerce-emails-source") =~ "Your own text"

    press(view, "commerce-emails-ours")
    view |> element("[data-role=gervaz-question] form") |> render_submit()
    at_rest(view)
    assert subject(view) =~ "Thank you for your order"
    undo(view)
    assert subject(view) =~ "Thanks"
  end

  test "a word in braces no email knows is told at its field while somebody types", %{
    keeper: keeper
  } do
    view = open(keeper)
    press(view, "commerce-emails-change")

    typed = fn text ->
      view
      |> element("#commerce-emails-text form")
      |> render_change(%{"form" => %{"heading" => "Thanks", "text" => text}})
      |> unmarked()
    end

    wrong = typed.("Hi {nombree}, we pack it.")
    assert wrong =~ "{nombree} is not a word this email knows"
    assert wrong =~ "or no braces: {name}"
    refute typed.("Hi {name}, we pack it.") =~ "is not a word this email knows"
    refute typed.("Hi {na") =~ "is not a word this email knows"
  end

  defp written(site) do
    {:ok, kind} = Kind.fetch("confirm", site.id)
    Templates.written(kind, Templates.of("confirm", site.id), "en", site.id)
  end

  test "it says where a text is from, and who may translate gets to its words", %{
    keeper: keeper,
    site: site,
    world: world
  } do
    speaks(world, ["en", "ar"])
    view = open(keeper)
    refute has_element?(view, "[data-testid=commerce-emails-translations]")

    render_click(view, "language", %{"option" => "ar"})
    at_rest(view)
    assert words(view, "commerce-emails-not-written") =~ "Not written in Arabic yet"
    assert words(view, "commerce-emails-source") =~ "English text it came with"

    {:ok, kind} = Kind.fetch("confirm", site.id)
    translates(world, "ar", Map.new(Words.of(kind), &{&1, "شكرا"}))
    view = open(admin_conn(site, @keeper ++ ["admin:dashboard:runtime:translation"]))
    render_click(view, "language", %{"option" => "ar"})
    at_rest(view)
    assert subject(view) =~ "شكرا"
    assert words(view, "commerce-emails-source") =~ "page Translations"

    view |> element("[data-testid=commerce-emails-translations]") |> render_click()
    {to, _flash} = assert_redirect(view)
    assert to =~ "/admin/dashboard/runtime/translations?translations_filter_language=ar"
  end

  test "a test goes to who asks for it, says so, and is no email of the numbers", %{
    keeper: keeper,
    world: world
  } do
    view = open(keeper)
    press(view, "commerce-emails-try")
    save(view, "commerce-emails-trial", %{"email" => "refund", "language" => "en"})

    assert [%{trial: true, email: "refund", to: to}] = letters(world)
    assert toasts(view) =~ to_string(to)
    mails_go(world)
    assert [%{state: :sent}] = letters(world)
    assert words(open(keeper), "commerce-emails-stat-sent") =~ "0"
  end

  test "what was sent shows its address to who may see buyers, and is sent again by them", %{
    keeper: keeper,
    site: site,
    world: world
  } do
    world |> sold(:mug, email: "mara@example.com") |> mails_go()
    [letter] = letters(world, "confirm")

    sent = words(open(keeper), "commerce-emails-sent")
    assert sent =~ "Order confirmed"
    assert sent =~ "Hidden from you"

    view = open(admin_conn(site, @keeper ++ @packer))
    assert words(view, "commerce-emails-sent") =~ "mara@example.com"
    send(view.pid, {:row_action, "letter_again", %{"id" => letter.id}})
    at_rest(view)
    assert [_first, %{state: :waiting}] = letters(world, "confirm")
  end

  test "an open page shows an email that goes meanwhile", %{keeper: keeper, world: world} do
    view = open(keeper)
    assert words(view, "commerce-emails-stat-sent") =~ "0"
    world |> sold(:mug) |> mails_go()
    at_rest(view)
    send(view.pid, MishkaCommerceWeb.Shared.Paced.tick())
    at_rest(view)
    assert words(view, "commerce-emails-stat-sent") =~ "1"
  end

  test "who may not change the mailer sees who it comes from, and who may changes it", %{
    keeper: keeper,
    site: site
  } do
    # The site served here is the masters' own, so its mailer is a master's alone, whatever its admins hold.
    for conn <- [keeper, admin_conn(site, @keeper ++ ["admin:dashboard:setting"])] do
      view = open(conn)
      refute has_element?(view, "[data-testid=commerce-emails-sender-change]")
      assert words(view, "commerce-emails-sender-kept") =~ "email settings of the CMS"
    end

    master = Admin.create_admin("master-#{System.unique_integer([:positive])}@example.com")
    :ok = AdminSite.keep(master, site.id)
    view = open(Admin.log_in(Admin.build_conn_for_host(), master))
    refute has_element?(view, "[data-testid=commerce-emails-sender-kept]")
    press(view, "commerce-emails-sender-change")

    sender = %{
      "name" => "Kiln & Co",
      "address" => "shop@example.com",
      "reply" => "us@example.com"
    }

    save(view, "commerce-emails-sender", %{sender | "address" => "not one"})
    assert render(view) =~ "This is not an email address."
    save(view, "commerce-emails-sender", sender)

    assert Mailer.from_address(site.id) == "shop@example.com"
    assert words(view, "commerce-emails-sender-lines") =~ "us@example.com"
  end

  test "an email comes from the store by its name, and not from the installation", %{
    keeper: keeper,
    site: site,
    world: world
  } do
    title = CoreSettings.get("site.title")
    on_exit(fn -> CoreSettings.put("site.title", title) end)
    CoreSettings.put("site.title", "The installation")
    name = StoreName.of(site.id)

    view = open(keeper)
    refute words(view, "commerce-emails-sender-lines") =~ "The installation"
    press(view, "commerce-emails-try")
    save(view, "commerce-emails-trial", %{"email" => "refund", "language" => "en"})
    mails_go(world)
    assert_received {:email, %{subject: "[Test] " <> _rest, from: {^name, _address}}}
  end

  test "the records of the domain are looked up, and one that is not there says what to do", %{
    keeper: keeper,
    site: site
  } do
    texts = %{
      "example.com" => ["other", "v=spf1 -all"],
      "k1._domainkey.example.com" => ["k=rsa; p=AA"]
    }

    Application.put_env(:mishka_commerce, Domains, lookup: &Map.get(texts, &1, []))
    on_exit(fn -> Application.delete_env(:mishka_commerce, Domains) end)
    MishkaCmsCore.Settings.put("mailer.from", "shop@example.com", site_id: site.id)

    view = open(keeper)
    assert words(view, "commerce-emails-record-spf") =~ "Found"
    assert words(view, "commerce-emails-record-dkim") =~ "Found"
    assert words(view, "commerce-emails-record-dmarc") =~ "Missing"
    press(view, "commerce-emails-record-dmarc")
    assert render(view) =~ "_dmarc.example.com"

    Application.put_env(:mishka_commerce, Domains, lookup: fn _name -> :error end)
    press(view, "commerce-emails-records-again")
    assert words(view, "commerce-emails-record-dmarc") =~ "Not known"
  end

  test "the address of the test orders and the notices of the team are kept", %{
    keeper: keeper,
    site: site
  } do
    view = open(keeper)
    press(view, "commerce-emails-test-address-change")
    save(view, "commerce-emails-test-address", %{"address" => "tests@example.com"})
    assert Settings.get("commerce.emails.test_address", site.id) == "tests@example.com"
    assert words(view, "commerce-emails-test-address") =~ "tests@example.com"

    render_click(view, "setting", %{"key" => "commerce.notices.order"})
    at_rest(view)
    refute Settings.get("commerce.notices.order", site.id)
  end

  test "the texts are a file, for who keeps the storefront", %{keeper: keeper, site: site} do
    path = MishkaCommerceWeb.EmailTextsExportController.path(site.id, ["email", "heading"])
    file = keeper |> get(path) |> response(200)
    assert file =~ "Order confirmed"

    assert_error_sent(404, fn -> site |> admin_conn(@packer) |> get(path) end)
  end

  defp toasts(view) do
    view
    |> render()
    |> LazyHTML.from_document()
    |> LazyHTML.query("[data-role=gervaz-toast]")
    |> Enum.map_join(" ", &LazyHTML.text/1)
    |> unmarked()
  end
end
