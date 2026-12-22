# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.SavedViewTest do
  use MishkaCommerce.DataCase, async: true

  alias MishkaCommerce.Test

  @view %{page: "orders", name: "To ship", filters: %{"delivery" => "to_ship"}}

  setup do
    store = Test.store()
    %{store: store, packer: Test.actor(store, :packer), clerk: Test.actor(store, :packer)}
  end

  defp keep(actor, input),
    do: MishkaCommerce.save_view(Map.merge(@view, input), actor: actor, tenant: actor.site_id)

  defp names(actor, page \\ "orders") do
    page
    |> MishkaCommerce.saved_views!(actor: actor, tenant: actor.site_id)
    |> Enum.map(& &1.name)
  end

  test "a view of one's own is seen by nobody else, one of the store by all of them", %{
    packer: packer,
    clerk: clerk
  } do
    assert {:ok, _mine} = keep(packer, %{})
    assert {:ok, _shared} = keep(packer, %{name: "Paid by card", scope: :store})

    assert names(packer) == ["To ship", "Paid by card"]
    assert names(clerk) == ["Paid by card"]
    assert names(packer, "products") == []
  end

  test "another store sees neither", %{packer: packer} do
    assert {:ok, _shared} = keep(packer, %{scope: :store})
    assert names(Test.actor(Test.store(), :packer)) == []
  end

  test "its keeper takes it away; one of the store, who holds the settings too", %{
    store: store,
    packer: packer,
    clerk: clerk
  } do
    {:ok, mine} = keep(packer, %{})
    {:ok, shared} = keep(packer, %{name: "Paid by card", scope: :store})
    keeper = Test.actor(store, ["admin:dashboard:commerce:settings"])

    for {view, actor} <- [{mine, keeper}, {shared, clerk}],
        do: assert({:error, _refused} = MishkaCommerce.remove_view(view, actor: actor))

    assert :ok = MishkaCommerce.remove_view(shared, actor: keeper)
    assert :ok = MishkaCommerce.remove_view(mine, actor: packer)
  end

  test "nobody without a page of the shop keeps one", %{store: store} do
    blogger = Test.actor(store, ["admin:dashboard:blog:post"])
    assert {:error, %Ash.Error.Forbidden{}} = keep(blogger, %{})
  end

  test "it keeps what a filter form sends, and nothing else", %{packer: packer} do
    fits = %{"tags" => ["a", "b"], "paid" => %{"from" => "1", "to" => "2"}}
    assert {:ok, %{filters: ^fits}} = keep(packer, %{filters: fits})

    for {field, value} <- [
          {:filters, %{"Not a name" => "x"}},
          {:filters, %{"state" => 1}},
          {:filters, %{"state" => String.duplicate("a", 4_001)}},
          {:filters, Map.new(1..41, &{"field_#{&1}", "x"})},
          {:sort, %{"column" => %{"deep" => ["x"]}}}
        ] do
      assert {:error, %Ash.Error.Invalid{} = refused} =
               keep(packer, %{field => value, name: "Other"})

      assert Exception.message(refused) =~ "is not a choice of filters"
    end
  end

  test "one name once a person and a list", %{packer: packer, clerk: clerk} do
    assert {:ok, _first} = keep(packer, %{})
    assert {:error, %Ash.Error.Invalid{} = taken} = keep(packer, %{})
    assert Exception.message(taken) =~ "is the name of a view you have already"
    assert {:ok, _other_list} = keep(packer, %{page: "returns"})
    assert {:ok, _other_person} = keep(clerk, %{})
  end

  test "what it keeps is what a filter form sends, and little of it", %{packer: packer} do
    good = %{
      "state" => ["paid", "waiting"],
      "placed_at" => %{"from" => "2026-01-01", "to" => ""},
      "q" => "mug"
    }

    assert {:ok, %{filters: ^good}} = keep(packer, %{filters: good})

    for bad <- [
          %{"Not a name" => "x"},
          %{"q" => 5},
          %{"q" => %{"deep" => %{"er" => "x"}}},
          %{"q" => String.duplicate("a", 4_001)},
          Map.new(1..41, &{"f#{&1}", "x"})
        ],
        do: assert({:error, %Ash.Error.Invalid{}} = keep(packer, %{name: "Bad", filters: bad}))

    for name <- [" ", String.duplicate("a", 33)],
        do: assert({:error, %Ash.Error.Invalid{}} = keep(packer, %{name: name}))
  end

  test "a master on All stores keeps views of that look alone", %{store: store, packer: packer} do
    master = Test.actor(store, :master)
    everywhere = %{master | site_id: nil}

    assert {:ok, view} =
             MishkaCommerce.master_save_view(Map.put(@view, :scope, :store), actor: everywhere)

    assert view.site_id == nil
    assert names(packer) == []

    assert [%{name: "To ship"}] =
             MishkaCommerce.master_saved_views!("orders", actor: everywhere)

    assert {:error, _refused} = MishkaCommerce.master_save_view(@view, actor: packer)
    assert :ok = MishkaCommerce.master_remove_view(view, actor: everywhere)
  end

  test "a view kept or taken away is told to the store's other admins", %{
    store: store,
    packer: packer
  } do
    MishkaCommerce.Topics.subscribe("views", store.site.id)
    {:ok, view} = keep(packer, %{scope: :store})
    id = view.id
    assert_receive {:commerce, "views", _created, %{id: ^id}}
    :ok = MishkaCommerce.remove_view(view, actor: packer)
    assert_receive {:commerce, "views", _deleted, %{id: ^id}}
  end
end
