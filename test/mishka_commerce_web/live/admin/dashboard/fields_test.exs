# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.FieldsTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import MishkaCommerce.Test.Custom, only: [fills: 3]

  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.{Catalogue, World}

  @moduletag :store
  @path "/admin/dashboard/commerce/fields"
  @keeper ["admin:dashboard:commerce:extend"]
  @reader @keeper ++ ["admin:dashboard:commerce:catalogue"]

  setup %{site: site} = context,
    do: Map.put(context, :keeper, admin_conn(site, @reader))

  defp by(store), do: [tenant: store.site.id, actor: Test.actor(store, @reader)]

  defp field!(store, facts),
    do: MishkaCommerce.add_field!(Map.merge(%{record: :product, name: "Glaze"}, facts), by(store))

  defp selling(store, name, custom) do
    world = %{World.world() | here: :shop, stores: %{shop: store}} |> World.person(:owner)
    world |> Catalogue.live(name) |> fills(name, custom)
  end

  defp names(store) do
    for field <- MishkaCommerce.list_fields!(by(store)),
        field.archived_at == nil,
        field.record == :product,
        do: {field.position, field.name}
  end

  defp open(conn, path \\ @path) do
    {:ok, view, _html} = live(conn, path)
    at_rest(view)
    view
  end

  defp press(view, testid) do
    view |> element("[data-testid='#{testid}']") |> render_click()
    at_rest(view)
  end

  defp row(view, table, label) do
    view |> element("##{table} button", label) |> render_click()
    at_rest(view)
  end

  defp sent(view, event, id) do
    send(view.pid, {:row_action, event, %{"id" => id}})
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
      assert has_element?(view, "#commerce-fields-store-pick")
      refute has_element?(view, "[data-testid=commerce-fields-card]")
    end

    test "who may not read the products is shown no product", %{store: store, site: site} do
      field!(store, %{})
      selling(store, :mug, %{"custom.glaze" => "Moss"})
      view = site |> admin_conn(@keeper) |> open()
      assert words(view, "commerce-fields-card") =~ "Glaze"
      refute words(view, "commerce-fields-preview") =~ "Mug"
    end
  end

  test "a field is added, and taken back by the toast", %{store: store} = context do
    view = open(context.keeper)
    assert words(view, "commerce-fields-card") =~ "No field here yet"
    press(view, "commerce-fields-kind-choice")

    fill(view, "commerce-fields-new", %{
      "name" => "Glaze",
      "record" => "product",
      "kind" => "choice",
      "choices" => "Oat, Moss, Ink",
      "places" => ["editor", "filter", "shop"]
    })

    assert said(view) =~ "Glaze is added, with the key custom.glaze."

    assert [%{kind: "choice", choices: ["Oat", "Moss", "Ink"], places: places}] =
             MishkaCommerce.list_fields!(by(store))

    assert Enum.sort(places) == [:editor, :filter, :shop]
    assert words(view, "commerce-fields-card") =~ "custom.glaze"
    assert words(view, "commerce-fields-stat-shop") =~ "1"
    undo(view)
    assert names(store) == []
  end

  test "a field with a wrong key stays in the form with the reason", %{store: store} = context do
    view = open(context.keeper)
    press(view, "commerce-fields-add")

    fill(view, "commerce-fields-new", %{
      "name" => "Weight",
      "key" => "Not a key!",
      "record" => "product",
      "kind" => "text",
      "places" => ["editor"]
    })

    assert view |> element("#commerce-fields-new") |> render() =~ "starts with custom."
    assert names(store) == []
  end

  test "a field is renamed, and its key and kind stay", %{store: store} = context do
    glaze = field!(store, %{})
    view = open(context.keeper)
    row(view, "commerce-fields-list-product", "Change")
    refute has_element?(view, "#commerce-fields-edit [name='form[key]']")
    refute has_element?(view, "#commerce-fields-edit [name='form[kind]']")
    fill(view, "commerce-fields-edit", %{"name" => "Finish", "places" => ["editor"]})
    assert %{name: "Finish", key: "custom.glaze"} = MishkaCommerce.get_field!(glaze.id, by(store))
    assert said(view) =~ "Finish"
  end

  test "a field is moved, and put back in its place", %{store: store} = context do
    [one, two] = for name <- ["One", "Two"], do: field!(store, %{name: name})
    view = open(context.keeper)
    sent(view, "field_up", one.id)
    assert said(view) =~ "One is the first field already"
    sent(view, "field_up", two.id)
    assert Enum.sort(names(store)) == [{0, "Two"}, {1, "One"}]
    undo(view)
    assert Enum.sort(names(store)) == [{0, "One"}, {1, "Two"}]
  end

  test "a deleted field waits under Deleted, and comes back with its values",
       %{store: store} = context do
    glaze = field!(store, %{})
    world = selling(store, :mug, %{"custom.glaze" => "Moss"})
    view = open(context.keeper)
    sent(view, "field_remove", glaze.id)
    assert view |> element("[data-role=gervaz-question]") |> render() |> unmarked() =~ "Glaze"
    agree(view)
    assert names(store) == []
    assert words(view, "commerce-fields-away-card") =~ "Glaze"
    refute words(view, "commerce-fields-card") =~ "Glaze"
    refute words(open(context.keeper), "commerce-fields-card") =~ "Glaze"
    row(view, "commerce-fields-away", "Bring back")
    assert names(store) == [{0, "Glaze"}]
    assert MishkaCommerce.Test.Custom.custom(world, :mug) == %{"custom.glaze" => "Moss"}
  end

  test "a deleted field goes for good only when asked again", %{store: store} = context do
    glaze = store |> field!(%{}) |> MishkaCommerce.archive_field!(by(store))
    view = open(context.keeper)
    sent(view, "field_erase", glaze.id)
    assert %{erase_at: nil} = MishkaCommerce.get_field!(glaze.id, by(store))
    agree(view)
    assert %{erase_at: %DateTime{}} = MishkaCommerce.get_field!(glaze.id, by(store))
    assert said(view) =~ "is being deleted for good"
  end

  test "each kind of record has its own list, in the address", %{store: store} = context do
    field!(store, %{})
    field!(store, %{record: :order, name: "Vat number"})
    view = open(context.keeper, @path <> "?tab=order")
    assert words(view, "commerce-fields-card") =~ "Vat number"
    refute words(view, "commerce-fields-card") =~ "custom.glaze"
    assert view |> open_tab("product") |> words("commerce-fields-card") =~ "custom.glaze"
  end

  defp open_tab(view, record) do
    render_patch(view, @path <> "?tab=#{record}")
    at_rest(view)
    view
  end

  test "an address that is no kind of record opens the products", context do
    view = open(context.keeper, @path <> "?tab=nothing")
    assert words(view, "commerce-fields-about") =~ "product"
  end

  test "a record type is made, with a record, and picked on a product",
       %{store: store} = context do
    view = open(context.keeper)
    press(view, "commerce-fields-type-add")

    fill(view, "commerce-fields-type", %{
      "name" => "Size chart",
      "picked_on" => ["product"],
      "fields" => %{"0" => %{"name" => "Height", "kind" => "number"}}
    })

    assert [%{name: "Size chart", key: "custom.size_chart", fields: [_height]} = type] =
             MishkaCommerce.list_record_types!(by(store))

    assert words(view, "commerce-fields-types-card") =~ "Size chart"
    assert names(store) == [{0, "Size chart"}]

    sent(view, "record_new", type.id)
    [%{"key" => height}] = type.fields
    fill(view, "commerce-fields-record", %{"name" => "Mugs", "values" => %{height => "12"}})

    assert [%{name: "Mugs", type_id: type_id, values: %{^height => "12"}}] =
             MishkaCommerce.list_type_records!(by(store))

    assert type_id == type.id
    sent(view, "type_records", type.id)
    assert has_element?(view, "[data-testid=commerce-fields-record]", "Mugs")

    sent(view, "type_remove", type.id)
    agree(view)
    assert names(store) == []
    undo(view)
    assert names(store) == [{0, "Size chart"}]
  end

  test "it looks at a real product, for the team and for a buyer", %{store: store} = context do
    field!(store, %{places: [:editor, :shop]})
    field!(store, %{name: "Shelf", places: [:editor]})
    selling(store, :mug, %{"custom.glaze" => "Moss", "custom.shelf" => "B4"})
    view = open(context.keeper)
    assert words(view, "commerce-fields-preview") =~ "Mug"
    assert words(view, "commerce-fields-preview-team") =~ "B4"
    assert words(view, "commerce-fields-preview-shop") =~ "Moss"
    refute words(view, "commerce-fields-preview-shop") =~ "B4"
  end

  test "another person's change is seen on an open page", %{store: store} = context do
    view = open(context.keeper)
    field!(store, %{name: "Kiln"})
    at_rest(view)
    assert words(view, "commerce-fields-card") =~ "Kiln"
  end
end
