# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.PublishTest do
  use MishkaCommerce.Test.Case, async: true

  import ExUnit.CaptureLog
  import MishkaCommerce.Test.Catalogue

  alias MishkaCommerce.Events

  defp shop, do: world() |> store(:kiln) |> person(:owner)
  defp publish(world), do: MishkaCommerce.publish_product(thing(world, :mug), as(world))

  defp publishes(world, opts \\ []), do: act(world, "publishes", &publish/1, opts)

  test "a product goes live, once" do
    shop()
    |> draft(:mug, draft_step: 4)
    |> publishes(keep: :mug)
    |> assert_ok()
    |> assert_told(Events.product_published())
    |> assert_announced("products", :changed)
    |> then(fn world ->
      assert %{status: :live, draft_step: nil, published_at: %DateTime{}} = thing(world, :mug)
      world
    end)
    |> publishes()
    |> assert_refused("a draft or a hidden product only")
  end

  test "it needs a photo and a price on each variant, and no plugin is asked before" do
    test = self()

    shop()
    |> answer(Events.product_before_publish(), fn payload ->
      send(test, :asked)
      {:ok, payload}
    end)
    |> draft(:mug, photos: [], price: nil)
    |> publishes()
    |> assert_refused("before it goes live")
    |> tap(fn _world -> refute_received :asked end)
    |> draft(:mug)
    |> publishes()
    |> assert_ok()
    |> tap(fn _world -> assert_received :asked end)
  end

  test "a plugin that refuses keeps it a draft, with its sentence" do
    shop()
    |> draft(:mug)
    |> answer(Events.product_before_publish(), fn %{product: %{status: :draft}} ->
      {:refuse, "Its photo is too small."}
    end)
    |> assert_unchanged(&publishes/1)
    |> assert_refused("too small")
    |> refute_told(Events.product_published())
  end

  test "a plugin that raises keeps it a draft" do
    planted = "planted-#{System.unique_integer([:positive])}"

    log =
      capture_log(fn ->
        shop()
        |> draft(:mug)
        |> answer(Events.product_before_publish(), fn _payload -> raise planted end)
        |> assert_unchanged(&publishes/1)
        |> assert_refused("stopped with an error")
      end)

    assert log =~ "ProductBeforePublish on commerce:product:before_publish failed: RuntimeError"
    refute log =~ planted
  end

  test "a plugin may keep a product from being deleted" do
    shop()
    |> draft(:mug)
    |> answer(Events.product_before_delete(), fn _payload -> {:refuse, "Still on the poster."} end)
    |> assert_unchanged(fn world ->
      act(world, "deletes", &MishkaCommerce.delete_product(thing(&1, :mug), as(&1)))
    end)
    |> assert_refused("poster")
  end

  test "a live product can't be left without its photo or a price" do
    world = live(shop(), :mug)
    id = variant(world, :mug).id

    for {content, sentence} <- [
          {%{photos: []}, "need at least one before"},
          {%{variants: [%{id: id, price_minor: nil}]}, "is needed on every variant"},
          {%{variants: [%{id: id, active: false}]}, "at least one on sale"}
        ] do
      world
      |> assert_unchanged(
        &act(&1, "saves", fn world -> save(world, :mug, %{content: content}) end)
      )
      |> assert_refused(sentence)
    end
  end

  test "it is hidden, taken back, put away and brought back as a draft" do
    move = fn world, function ->
      act(world, "#{function}", &apply(MishkaCommerce, function, [thing(&1, :mug), as(&1)]),
        keep: :mug
      )
    end

    world = live(shop(), :mug)

    for {function, status} <- [
          hide_product: :hidden,
          unpublish_product: :draft,
          publish_product: :live,
          archive_product: :archived,
          restore_product: :draft
        ],
        reduce: world do
      world ->
        world = world |> move.(function) |> assert_ok()
        assert thing(world, :mug).status == status
        world
    end
    |> move.(:archive_product)
    |> move.(:publish_product)
    |> assert_refused("a draft or a hidden product only")
    |> move.(:hide_product)
    |> assert_refused("bring it back first")
  end
end
