# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.FieldPrivacyTest do
  @moduledoc """
  Who may read what a record has in the custom fields of a store: who may read the record, and a visitor what the store put on the
  shop. No other door tells it, not the copy a filter asks, not a filter that guesses, not a rule that is tried out.
  """

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Buyers, Catalogue, Custom, Sales, Storefront}
  require Ash.Query

  alias Ash.Error.Query.NotFound
  alias Ash.Resource.Info
  alias MishkaCommerce.Catalogue.ProductExport
  alias MishkaCommerce.Custom.{Carriers, Field, FieldValue}
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Storefront.Listing

  @extend ["admin:dashboard:commerce:extend"]
  @orders ["admin:dashboard:commerce:order"]
  @secret "warehouse nine"

  setup do
    world =
      world()
      |> store(:kiln)
      |> person(:owner)
      |> field(:shelf, places: [:editor, :filter])
      |> field(:glaze, kind: "choice", choices: ["Oat", "Moss"], places: [:editor, :filter])
      |> field(:vat, record: :order, places: [:editor, :filter])
      |> field(:shoe, record: :customer, places: [:editor, :filter])
      |> live(:mug)
      |> customer(:mara)

    world =
      world
      |> sold(:one, customer_id: thing(world, :mara).id)
      |> fills(:mug, %{"custom.shelf" => @secret, "custom.glaze" => "Oat"})
      |> assert_ok()
      |> fills(:one, %{"custom.vat" => @secret})
      |> assert_ok()
      |> fills(:mara, %{"custom.shoe" => @secret})
      |> assert_ok()

    %{world: world}
  end

  defp nothing?({:ok, []}), do: true
  defp nothing?({:error, %Ash.Error.Forbidden{}}), do: true
  defp nothing?({:error, %{errors: errors}}), do: Enum.any?(errors, &is_struct(&1, NotFound))
  defp nothing?(_answer), do: false

  describe "the copy a filter asks" do
    test "is read by nobody directly, whatever they hold", %{world: world} do
      for {name, holds} <- [extend: @extend, owner: nil, master: nil] do
        world = person(world, name, holds)
        assert nothing?(Ash.read(FieldValue, as(world)))

        case Field |> Ash.Query.load(:values) |> Ash.read(as(world)) do
          {:ok, fields} -> assert Enum.all?(fields, &(&1.values == []))
          answer -> assert nothing?(answer)
        end
      end

      assert nothing?(Ash.read(FieldValue, tenant: site_id(world), actor: nil, authorize?: true))
      other = store(world, :other)
      assert Ash.read!(FieldValue, tenant: site_id(other), authorize?: false) == []
    end

    test "gives its words to nobody, also beside a record they read", %{world: world} do
      for {record, name} <- [product: :mug, order: :one, customer: :mara] do
        loaded =
          record
          |> Carriers.resource()
          |> Ash.get!(thing(world, name).id, as(world))
          |> Ash.load!(:field_values, as(world))

        assert [%FieldValue{words: %Ash.ForbiddenField{}, number: %Ash.ForbiddenField{}} | _more] =
                 loaded.field_values
      end
    end

    test "keeps them out of the API and of a log", %{world: world} do
      public = Enum.map(Info.public_fields(FieldValue), & &1.name)
      assert public -- [:record_id, :field_id] == []

      values = Ash.read!(FieldValue, tenant: site_id(world), authorize?: false)
      assert Enum.any?(values, &(&1.words == @secret))
      refute inspect(values) =~ @secret

      refute world |> thing(:one) |> Map.put(:custom, %{"custom.vat" => @secret}) |> inspect() =~
               @secret
    end
  end

  test "a filter and a sort from outside never take them" do
    for record <- Field.records() do
      query = record |> Carriers.resource() |> Ash.Query.new()

      for asked <- [%{field_values: %{words: @secret}}, %{custom: %{is_nil: false}}],
          do: assert(%{valid?: false} = Ash.Query.filter_input(query, asked))

      for asked <- ["field_values.words", "custom"],
          do: assert(%{valid?: false} = Ash.Query.sort_input(query, asked))
    end
  end

  test "a visitor finds nothing by a field the store keeps to itself", %{world: world} do
    found = fn world ->
      listing = Listing.read(visitor(world), %{"option" => %{"custom.glaze" => ["Moss"]}})
      {listing.asked.narrowed?, listing.count}
    end

    assert found.(world) == {false, 1}

    MishkaCommerce.update_field!(
      thing(world, :glaze),
      %{places: [:editor, :shop, :filter]},
      as(world)
    )

    :sys.get_state(MishkaCommerce.Storefront.Kept)
    assert found.(world) == {true, 0}
  end

  test "who may not see customers learns nothing of theirs", %{world: world} do
    world = person(world, :clerk, @orders)
    id = thing(world, :mara).id

    assert nothing?(MishkaCommerce.get_customer(id, as(world)))
    asked = %{customer: %{field_values: %{words: @secret}}}
    assert %{valid?: false} = Ash.Query.filter_input(Order, asked)
  end

  test "the records of a record type are for who keeps the fields", %{world: world} do
    world =
      world |> record_type(:care) |> type_record(:wash, :care, %{"notes" => @secret})

    assert {:ok, [_one]} =
             world |> person(:maker, @extend) |> as() |> MishkaCommerce.list_type_records()

    assert nothing?(
             world
             |> person(:clerk, @orders)
             |> as()
             |> MishkaCommerce.list_type_records()
           )

    assert nothing?(MishkaCommerce.list_type_records(tenant: site_id(world), authorize?: true))
  end

  test "the file of an export is for who may read the products", %{world: world} do
    clerk = world |> person(:clerk, @extend) |> as()
    wanted = %{columns: ["name", "custom.shelf"]}
    refute wanted |> ProductExport.stream(clerk) |> Enum.join() =~ @secret
    assert wanted |> ProductExport.stream(as(world)) |> Enum.join() =~ @secret
  end
end
