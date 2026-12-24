# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.SegmentsTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  alias MishkaCmsCore.ErrorsExceptions.NotFoundError
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.Kinds.EmailAt

  @moduletag :store
  @path "/admin/dashboard/commerce/segments"
  @keeper ["admin:dashboard:commerce:customer"]
  @both @keeper ++ ["admin:dashboard:commerce:discount"]

  defp by(store), do: [tenant: store.site.id, actor: Test.actor(store, @both)]

  defp customer(store, name, facts) do
    email = String.downcase(String.replace(name, " ", ".")) <> "@example.com"
    MishkaCommerce.create_customer!(Map.merge(%{name: name, email: email}, facts), by(store))
  end

  defp segment(store, name \\ "Studios", tag \\ "Studio") do
    conditions = [%{"field" => "tag", "op" => "has", "value" => tag}]
    MishkaCommerce.create_segment!(%{name: name, conditions: conditions}, by(store))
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

  defp undo(view) do
    view |> element("[data-role=gervaz-toast] button", "Undo") |> render_click()
    at_rest(view)
  end

  defp names(store),
    do: [] |> Kernel.++(by(store)) |> MishkaCommerce.list_segments!() |> Enum.map(& &1.name)

  setup %{site: site, store: store} = context do
    customer(store, "Mara Voss", %{tag: "Studio", agreed: true})
    customer(store, "Finn Oder", %{tag: "Studio"})
    customer(store, "Ada Whitfield", %{tag: "Cafe"})
    Map.merge(context, %{keeper: admin_conn(site, @keeper)})
  end

  test "the page counts who fits now, and shows who is in the picked one", %{
    keeper: keeper,
    store: store
  } do
    %{id: id} = segment(store)
    segment(Test.store(), "Elsewhere")
    view = open(keeper)
    refute render(view) =~ "Elsewhere"
    assert words(view, "commerce-segments-tile-buyers") =~ "2"
    assert words(view, "commerce-segments-tile-mail") =~ "1"
    assert words(view, "commerce-segments-tile-largest") =~ "Studios"

    view = open(keeper, "#{@path}?seg=#{id}")
    assert words(view, "commerce-segment-conditions") =~ "Has the tag Studio"
    assert words(view, "commerce-segment-now") =~ "2"
    members = view |> element("#commerce-segment-members-#{id}") |> render()
    assert members =~ "mara.voss@example.com" and members =~ "finn.oder@example.com"
    refute members =~ "ada.whitfield"
    refute has_element?(view, "[data-testid=commerce-segment-discount]")
  end

  test "the largest is open until another is pressed", %{keeper: keeper, store: store} do
    assert has_element?(open(keeper), "[data-testid=commerce-segment-none]")
    segment(store, "Cafes", "Cafe")
    segment(store)
    segment(store, "Hotels", "Hotel")
    view = open(keeper)
    refute has_element?(view, "[data-testid=commerce-segment-none]")
    assert words(view, "commerce-segment-picked") =~ "Studios"
  end

  test "with nobody in it says so of the email too", %{keeper: keeper, store: store} do
    %{id: id} = segment(store, "Hotels", "Hotel")
    view = open(keeper, "#{@path}?seg=#{id}")
    assert words(view, "commerce-segment-mail") =~ "nobody yet"
    refute words(view, "commerce-segment-mail") =~ "everyone"
  end

  test "a segment of another store, or none, picks nothing", %{keeper: keeper} do
    theirs = segment(Test.store(), "Elsewhere")

    for id <- [theirs.id, "nonsense"] do
      view = open(keeper, "#{@path}?seg=#{id}")
      assert has_element?(view, "[data-testid=commerce-segment-none]")
      refute render(view) =~ "Elsewhere"
    end
  end

  test "somebody without the buyers' right cannot open it, nor its file", %{
    site: site,
    store: store
  } do
    %{id: id} = segment(store)
    seller = admin_conn(site, ["admin:dashboard:commerce:discount"])
    assert {:error, {_kind, %{to: to}}} = live(seller, "#{@path}?seg=#{id}")
    refute to =~ "segments"
    assert_raise NotFoundError, fn -> get(seller, "#{@path}/#{id}/buyers") end
  end

  test "the file has only who agreed to email", %{keeper: keeper, store: store} do
    %{id: id} = segment(store)
    file = keeper |> get("#{@path}/#{id}/buyers") |> response(200)
    assert file =~ "mara.voss@example.com"
    refute file =~ "finn.oder@example.com"
  end

  test "an idea opens the form filled in, and a saved one is picked, with an Undo", %{
    keeper: keeper,
    store: store
  } do
    view = open(keeper)
    assert words(view, "commerce-segments-idea-guest") =~ "3"
    assert words(view, "commerce-segments-idea-no_mail") =~ "Agreed to email is no"
    press(view, "commerce-segments-idea-guest")
    at_rest(view)
    form = element(view, "#commerce-segment-new form")
    assert render(form) =~ "Bought as a guest"
    render_submit(form, %{"form" => %{"name" => "Guests"}})

    assert at_rest(view) =~ "is saved. 3 buyers fit right now."
    assert names(store) == ["Guests"]
    assert words(view, "commerce-segment-now") =~ "3"
    refute has_element?(view, "[data-testid=commerce-segments-idea-guest]")
    undo(view)
    assert names(store) == []
  end

  test "a new one opens with one condition to fill in", %{keeper: keeper} do
    view = open(keeper)
    press(view, "commerce-segments-new")
    at_rest(view)
    assert has_element?(view, "#commerce-segment-new [data-row='0']")
    refute has_element?(view, "#commerce-segment-new [data-row='1']")
  end

  test "a new one that nobody fits says so as a warning, and one that somebody fits does not", %{
    keeper: keeper
  } do
    view = open(keeper)
    press(view, "commerce-segments-new")
    at_rest(view)

    fitting = fn tag ->
      conditions = %{"0" => %{"field" => "tag", "op" => "has", "value" => tag}}

      view
      |> element("#commerce-segment-new form")
      |> render_change(%{"form" => %{"name" => "Studios", "conditions" => conditions}})

      at_rest(view)
      notice = view |> element("#commerce-segment-new [role=alert]") |> render()
      {words(view, "commerce-segment-fits"), notice =~ "bg-[#fbf1df]"}
    end

    assert words(view, "commerce-segment-fits") =~ "Fill in a condition"
    assert {"2 buyers fit" <> _rest, false} = fitting.("Studio")
    assert {"Nobody fits right now." <> _rest, true} = fitting.("Nothing")
  end

  test "what is pressed is the segment that was drawn, whichever was picked since", context do
    %{site: site, store: store} = context
    [studios, makers] = [segment(store), segment(store, "Makers")]
    view = open(admin_conn(site, @both), "#{@path}?seg=#{makers.id}")

    view
    |> with_target("#commerce-segment-rename-host")
    |> render_click("open", %{record_id: studios.id})

    at_rest(view)

    assert view |> element("#commerce-segment-rename") |> render() |> unmarked() =~
             "Rename Studios"

    assert unmarked(render_click(view, "ask_remove", %{"id" => studios.id})) =~ "Delete Studios?"
  end

  test "it is renamed, and deleted when nothing uses it, each with an Undo", %{
    site: site,
    store: store
  } do
    studios = segment(store)
    view = open(admin_conn(site, @both), "#{@path}?seg=#{studios.id}")
    assert has_element?(view, "[data-testid=commerce-segment-discount]")

    press(view, "commerce-segment-rename-open")

    at_rest(view)

    view
    |> element("#commerce-segment-rename form")
    |> render_submit(%{"form" => %{"name" => "Makers"}})

    assert at_rest(view) =~ "Makers"
    assert names(store) == ["Makers"]
    undo(view)
    assert names(store) == ["Studios"]

    club =
      MishkaCommerce.create_discount!(
        %{name: "Club", kind: "percent", percent: 10, code: "CLUB", segment_id: studios.id},
        by(store)
      )

    view = open(admin_conn(site, @both), "#{@path}?seg=#{studios.id}")

    assert unmarked(press(view, "commerce-segment-remove")) =~ "Club is only for this segment"
    assert names(store) == ["Studios"]

    club
    |> MishkaCommerce.pause_discount!(by(store))
    |> MishkaCommerce.remove_discount!(by(store))

    view = open(admin_conn(site, @both), "#{@path}?seg=#{studios.id}")
    press(view, "commerce-segment-remove")
    view |> element("[data-role=gervaz-question] form") |> render_submit(%{})
    assert at_rest(view) =~ "is deleted."
    assert names(store) == []
    undo(view)
    assert names(store) == ["Studios"]
  end

  test "who is in it is read again with every change, and no more once somebody else deleted it",
       %{
         keeper: keeper,
         store: store
       } do
    %{id: id} = studios = segment(store)
    view = open(keeper, "#{@path}?seg=#{id}")
    members = "commerce-segment-members-#{id}"
    :erlang.trace(view.pid, true, [:receive])

    customer(store, "Noa Lind", %{tag: "Studio"})
    at_rest(view)
    assert_received {:trace, _page, :receive, {_live, :send_update, {{_table, ^members}, _again}}}
    left_unread()

    MishkaCommerce.remove_segment!(studios, by(store))
    at_rest(view)
    refute_received {:trace, _page, :receive, {_live, :send_update, {{_table, ^members}, _again}}}
  end

  defp left_unread do
    receive do
      {:trace, _page, :receive, _message} -> left_unread()
    after
      0 -> :ok
    end
  end

  test "it is deleted only by the answer to the question", %{keeper: keeper, store: store} do
    %{id: id} = segment(store)
    render_hook(open(keeper, "#{@path}?seg=#{id}"), "remove", %{})
    assert names(store) == ["Studios"]
  end

  test "a master on All stores sees every store's, each named", %{conn: conn, store: store} do
    other = Test.store()
    segment(store)
    customer(other, "Somebody", %{tag: "Studio"})
    %{id: id} = segment(other, "Elsewhere")
    view = open(conn, "#{@path}?seg=#{id}")
    html = render(view)
    assert html =~ "Studios" and html =~ other.site.name
    assert words(view, "commerce-segments-tile-all") =~ "2"
    refute has_element?(view, "[data-testid=commerce-segments-ideas]")
    assert words(view, "commerce-segment-now") =~ "1"

    assert view |> element("#commerce-segment-members-#{id}") |> render() =~
             "somebody@example.com"
  end

  test "a plugin's field is in what a segment can look at", %{keeper: keeper, store: store} do
    row = "[data-testid='commerce-segments-field-#{EmailAt.info().key}']"
    refute has_element?(open(keeper), row)
    Test.plug_in(store, EmailAt)
    assert has_element?(open(keeper), row)
  end
end
