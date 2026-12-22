# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.GateTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  alias MishkaCommerce.Test
  alias MishkaCommerceWeb.Templates
  alias MishkaCommerceWeb.Templates.Gate
  alias MishkaCommerceWeb.Test.{Gated, GatedLive}
  alias MishkaGervaz.Resource.Info.Table
  alias MishkaGervaz.Table.Templates.Table, as: Stock

  @columns ~w(ColOpen ColHidden ColMaster ColOrders ColCost)
  @filters ~w(FilterOpen FilterMaster FilterOrders FilterGrouped)
  @rows ~w(ActOpen ActMaster ActOrders ActNever ActRemove)
  @bulk ~w(BulkOpen BulkMaster BulkArchived)
  @values ~w(value-name value-hint value-margin value-price value-cost)

  # Each template with the parts of a table it draws: those must be the stock template's to a word.
  @templates [
    {Templates.Rows, [@columns, @filters, @rows, @bulk, @values]},
    {Templates.MiniRows, [@columns, @rows, @values]},
    {Templates.Gallery, [@filters, @rows, @bulk, @values]},
    {Templates.Lanes, [@columns, @filters, @rows, @bulk, @values]},
    {Templates.GroupedList, [@columns, @filters, @rows, @values]},
    {Templates.Stream, [@filters, @rows, @values]},
    {Templates.EditGrid, [@columns, @filters, @values]},
    {Templates.StepCards, [@rows, @values]},
    {Templates.Tracking, [@values]}
  ]

  setup tags, do: gated(tags)

  defp gated(%{store: %{site: %{id: site_id}} = store}) do
    user = [
      master: Test.actor(store, :master),
      admin: Test.actor(store, :shop_manager),
      staff: Test.actor(store, ["admin:dashboard:commerce:stock"])
    ]

    record = row!(site_id, "value-name")
    on_exit(fn -> Ash.DataLayer.Ets.stop(Gated) end)
    %{users: user, record: record}
  end

  defp gated(_tags), do: :ok

  defp row!(site_id, name) do
    Ash.create!(
      Gated,
      %{
        site_id: site_id,
        name: name,
        hint: "value-hint",
        margin: "value-margin",
        price: "value-price",
        cost: "value-cost"
      },
      authorize?: false,
      tenant: site_id
    )
  end

  defp open(conn, template, user) do
    session = %{"template" => template, "user" => user, "test" => self()}
    {:ok, view, _html} = live_isolated(conn, GatedLive, session: session)
    render_async(view)
    view
  end

  defp send_by_hand(view, event, params) do
    view |> with_target("#gated") |> render_hook(event, params)
    render(view)
  end

  defp drawn(view, id) do
    send_by_hand(view, "toggle_select", %{"id" => id})
    html = render(view)

    for word <- @columns ++ @filters ++ @rows ++ @bulk ++ @values ++ ["ForbiddenField"],
        html =~ word,
        do: word
  end

  @tag :store
  test "every template shows a person what the stock template shows them, and no more", %{
    conn: conn,
    users: users,
    record: record
  } do
    for {who, user} <- users do
      stock = drawn(open(conn, Stock, user), record.id)

      for {template, parts} <- @templates do
        drawn = drawn(open(conn, template, user), record.id)
        told = "#{inspect(template)} for #{who}"

        refute "ForbiddenField" in drawn, "#{told} prints a field that is closed"
        assert drawn -- stock == [], "#{told} shows what is closed"
        parts = List.flatten(parts)
        missing = Enum.filter(stock, &(&1 in parts)) -- drawn
        assert missing == [], "#{told} hides #{inspect(missing)}, which is open"
      end
    end
  end

  @tag :store
  test "the three people see three different tables", %{conn: conn, users: users, record: record} do
    seen = Map.new(users, fn {who, user} -> {who, drawn(open(conn, Stock, user), record.id)} end)

    assert "ColMaster" in seen.master and "value-cost" in seen.master and
             "BulkMaster" in seen.master

    assert "ActOrders" in seen.admin and "ActMaster" not in seen.admin
    assert "value-cost" not in seen.admin and "FilterMaster" not in seen.admin
    assert "ColOrders" not in seen.staff and "ActOrders" not in seen.staff
  end

  @tag :store
  test "a hidden action is refused when its event is sent by hand, in every template", %{
    conn: conn,
    users: users,
    record: record
  } do
    for {template, _parts} <- @templates do
      view = open(conn, template, users[:staff])

      for name <- ~w(act_master act_orders act_never move edit_cells not_an_action),
          event <- ["row_action", "custom_event"] do
        send_by_hand(view, event, %{
          "event" => name,
          "id" => record.id,
          "values" => Jason.encode!(%{id: record.id})
        })

        refute_received {:page, {:row_action, _name, _payload}},
                        "#{inspect(template)} ran #{name}"
      end

      send_by_hand(view, "toggle_select", %{"id" => record.id})

      for name <- ~w(bulk_master bulk_archived) do
        send_by_hand(view, "bulk_action", %{"action" => name})
        refute_received {:page, {:bulk_action, _name, _ids}}, "#{inspect(template)} ran #{name}"
      end

      for event <- ~w(delete destroy) do
        send_by_hand(view, event, %{"id" => record.id})
        assert Ash.get!(Gated, record.id, authorize?: false), "#{inspect(template)} ran #{event}"
      end

      send_by_hand(view, "expand_row", %{"id" => record.id})
      refute_received {:page, {:expand_row, _id}}
    end
  end

  @tag :store
  test "an open action still runs, for a record of the person's own store alone", %{
    conn: conn,
    users: users,
    record: %{id: id}
  } do
    %{id: other} = row!(Ash.UUID.generate(), "value-other")
    view = open(conn, Templates.Rows, users[:admin])

    send_by_hand(view, "row_action", %{"event" => "act_orders", "id" => id})
    assert_received {:page, {:row_action, "act_orders", %{"id" => ^id}}}

    send_by_hand(view, "row_action", %{"event" => "act_orders", "id" => other})
    refute_received {:page, {:row_action, _name, _payload}}

    send_by_hand(view, "toggle_select", %{"id" => id})
    send_by_hand(view, "bulk_action", %{"action" => "bulk_open"})
    assert_received {:page, {:bulk_action, _name, _ids}}
  end

  describe "the grid" do
    defp type(view, id, cells) do
      view |> element("#gated-sheet") |> render_submit(%{"rows" => %{id => cells}})
      render(view)
    end

    defp kept(id), do: Ash.get!(Gated, id, authorize?: false)

    @tag :store
    test "keeps what an open cell was given, and nothing of a closed one", %{
      conn: conn,
      users: users,
      record: %{id: id}
    } do
      type(open(conn, Templates.EditGrid, users[:staff]), id, %{
        "price" => "1",
        "cost" => "1",
        "name" => "1"
      })

      assert %{price: "value-price", cost: "value-cost", name: "value-name"} = kept(id)

      type(open(conn, Templates.EditGrid, users[:admin]), id, %{
        "price" => "2",
        "cost" => "2",
        "margin" => "2",
        "name" => "2"
      })

      assert %{price: "2", cost: "value-cost", margin: "value-margin", name: "2"} =
               kept(id)

      type(open(conn, Templates.EditGrid, users[:master]), id, %{"cost" => "3"})
      assert %{cost: "3"} = kept(id)
    end

    @tag :store
    test "reads the record again in the person's store before it saves", %{
      conn: conn,
      users: users,
      record: record
    } do
      other = row!(Ash.UUID.generate(), "value-other")
      view = open(conn, Templates.EditGrid, users[:admin])
      type(view, other.id, %{"price" => "4"})
      assert %{price: "value-price"} = kept(other.id)

      record
      |> Ash.Changeset.for_update(:update, %{site_id: other.site_id}, authorize?: false)
      |> Ash.update!()

      assert type(view, record.id, %{"price" => "4"}) =~ "You cannot change this any more"
      assert %{price: "value-price"} = kept(record.id)
      refute_received {:page, {:commerce_grid, :saved, _ids}}
    end
  end

  test "every table a Commerce template draws refuses the events its buttons do not send" do
    {:ok, modules} = :application.get_key(:mishka_commerce, :modules)

    tables =
      for resource <- modules,
          Spark.Dsl.is?(resource, Ash.Resource),
          MishkaGervaz.Resource in Spark.extensions(resource),
          template = Table.config(resource)[:presentation][:template],
          template |> inspect() |> String.starts_with?("MishkaCommerceWeb.Templates."),
          do: {resource, Map.get(Table.events(resource) || %{}, :hooks)}

    assert tables != []
    assert for({resource, hooks} <- tables, hooks != Gate.Hooks, do: resource) == []
  end

  test "a forbidden field is nothing, in the records loaded with a record too" do
    closed = %Ash.ForbiddenField{field: :cost, type: :attribute}
    assert Gate.open(%Gated{name: "Mug", cost: closed}) == %Gated{name: "Mug", cost: nil}
    assert Gate.open([%Gated{cost: closed}]) == [%Gated{cost: nil}]
  end
end
