# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.IoTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Buyers
  import Plug.Conn, only: [get_resp_header: 2]

  alias MishkaCmsCore.ErrorsExceptions.NotFoundError
  alias MishkaCmsCore.Test.{Admin, Factory}
  alias MishkaCommerce.Io.{Files, Running}
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.World

  alias MishkaGervaz.Form.Web.UploadHelpers

  @moduletag :store
  @path "/admin/dashboard/commerce/io"
  @keeper ["admin:dashboard:commerce:customer"]
  @form "#commerce-customers-io-form"
  @upload UploadHelpers.namespaced_upload_name(:files, "commerce-customers-io-form-form-1")

  setup %{store: store, site: site} do
    world = %{World.world() | here: :shop, stores: %{shop: store}}
    keeper = keeper(site)

    %{
      world: world,
      person: keeper,
      by: [tenant: site.id, actor: keeper],
      keeper: signed_in(keeper)
    }
  end

  defp keeper(site),
    do:
      Factory.unique_email("keeper")
      |> Admin.create_admin(site.id, @keeper)
      |> Ash.load!(:permissions, authorize?: false)

  defp signed_in(person), do: Admin.log_in(Admin.build_conn_for_host(), person)

  defp opened(conn, path) do
    {:ok, view, _html} = live(conn, path)
    at_rest(view)
    view
  end

  defp pressed(view, testid) do
    view |> element("[data-testid=#{testid}]") |> render_click()
    at_rest(view)
    view
  end

  defp form(conn),
    do: conn |> opened("/admin/dashboard/commerce/customers") |> pressed("commerce-customers-io")

  defp upload(view, name, text) do
    view
    |> file_input("#{@form} form", @upload, [%{name: name, content: text, type: "text/csv"}])
    |> render_upload(name)

    view
  end

  defp send_form(view, values) do
    view |> element("#{@form} form") |> render_submit(%{"form" => values})
    view
  end

  defp run_of(view, by) do
    assert {@path <> "/" <> id, _flash} = assert_redirect(view)
    MishkaCommerce.get_run!(id, by)
  end

  defp import_form(conn) do
    view = form(conn)
    view |> element("#{@form} form") |> render_change(%{"form" => %{"task" => "import"}})
    at_rest(view)
    view
  end

  test "a file is tried first, its problem rows are named, and it goes in for real", %{
    keeper: keeper,
    by: by
  } do
    text = "name,email\r\nMara,mara@example.com\r\nRob,nothing\r\n"

    view =
      keeper |> import_form() |> upload("people.csv", text) |> send_form(%{"task" => "import"})

    run = run_of(view, by)
    assert %{try: true, state: :waiting} = run

    page = opened(keeper, "#{@path}/#{run.id}")
    assert has_element?(page, "[data-testid=commerce-io-stop]")
    assert :ok = Running.go(run)
    at_rest(page)

    assert MishkaCommerce.list_customers!(by) == []
    assert words(page, "commerce-io-tile-added") =~ "1"
    assert words(page, "commerce-io-problems-card") =~ "Email"

    pressed(page, "commerce-io-for-real")
    assert :ok = run.id |> MishkaCommerce.get_run!(by) |> Running.go()
    at_rest(page)
    assert [%{name: "Mara"}] = MishkaCommerce.list_customers!(by)
    refute has_element?(page, "[data-testid=commerce-io-for-real]")
  end

  test "a file of the server is not read because its path was sent in the form", %{
    keeper: keeper,
    by: by
  } do
    path = Path.join(System.tmp_dir!(), "commerce-io-not-uploaded.csv")
    File.write!(path, "name,email\r\nMara,mara@example.com\r\n")
    on_exit(fn -> File.rm(path) end)

    file = %{"path" => path, "client_name" => "people.csv"}
    view = keeper |> import_form() |> send_form(%{"task" => "import", "files" => %{"0" => file}})
    at_rest(view)
    assert MishkaCommerce.list_runs!(by) == []
  end

  test "a file of another kind is refused in the form, before a run is made", %{
    keeper: keeper,
    by: by
  } do
    view =
      keeper |> import_form() |> upload("people.pdf", "%PDF") |> send_form(%{"task" => "import"})

    at_rest(view)
    assert has_element?(view, @form)
    assert MishkaCommerce.list_runs!(by) == []
  end

  test "a run is stopped and goes on from its page", %{keeper: keeper, by: by} do
    run = MishkaCommerce.start_run!(%{task: :export, list: "customers"}, by)
    page = keeper |> opened("#{@path}/#{run.id}") |> pressed("commerce-io-stop")
    assert %{state: :stopped} = MishkaCommerce.get_run!(run.id, by)
    pressed(page, "commerce-io-go-on")
    assert %{state: :waiting} = MishkaCommerce.get_run!(run.id, by)
  end

  describe "the finished file" do
    setup %{world: world, by: by} do
      customer(world, :mara, name: "Mara Voss")
      run = MishkaCommerce.start_run!(%{task: :export, list: "customers"}, by)
      :ok = Running.go(run)
      %{run: run}
    end

    test "is downloaded from the page of its run", %{keeper: keeper, run: run} do
      page = opened(keeper, "#{@path}/#{run.id}")
      page |> element("[data-testid=commerce-io-download]") |> render_click()
      {link, _flash} = assert_redirect(page)
      conn = get(keeper, link)
      assert response(conn, 200) =~ "Mara Voss"

      assert ["attachment; filename=\"customers-" <> _day] =
               get_resp_header(conn, "content-disposition")

      assert ["private, no-store"] = get_resp_header(conn, "cache-control")
    end

    test "is opened by nobody else, not without its link and not with an old one", %{
      keeper: keeper,
      site: site,
      person: person,
      run: run
    } do
      file = "#{@path}/#{run.id}/file"

      link =
        file <> "?" <> URI.encode_query(key: Files.sign(MishkaCommerce.TestEndpoint, run, person))

      assert keeper |> get(link) |> response(200)

      another = signed_in(keeper(site))
      assert_error_sent(404, fn -> get(another, link) end)
      assert_error_sent(404, fn -> get(keeper, file) end)

      old =
        Phoenix.Token.sign(MishkaCommerce.TestEndpoint, "commerce io file", {run.id, person.id},
          signed_at: System.system_time(:second) - 601
        )

      assert_error_sent(404, fn -> get(keeper, file <> "?" <> URI.encode_query(key: old)) end)
      assert_raise NotFoundError, fn -> live(another, "#{@path}/#{run.id}") end
    end
  end

  test "the list has a person's own runs alone", %{
    keeper: keeper,
    by: by,
    store: store,
    site: site
  } do
    MishkaCommerce.start_run!(%{task: :export, list: "customers"}, by)
    other = [tenant: site.id, actor: Test.actor(store, @keeper)]
    MishkaCommerce.start_run!(%{task: :export, list: "customers"}, other)
    page = opened(keeper, @path)
    assert [%{id: own} = run] = MishkaCommerce.list_runs!(by)

    assert Regex.scan(~r"/io/([0-9a-f-]{36})", render(page), capture: :all_but_first)
           |> Enum.uniq() == [[own]]

    assert render(page) =~ "Waiting"
    assert :ok = Running.go(run)
    at_rest(page)
    assert render(page) =~ "Done"
    refute render(page) =~ "Waiting"
  end

  test "a person without a list of their own never opens it", %{site: site} do
    assert {:error, {:redirect, _elsewhere}} =
             live(admin_conn(site, ["admin:dashboard:commerce:nothing"]), @path)
  end

  test "the format of a plugin is on the form of every list", %{keeper: keeper, store: store} do
    Test.plug_in(store, MyShop.TabFile)
    assert has_element?(form(keeper), "#{@form} option[value='my_shop.tab_file']")
  end
end
