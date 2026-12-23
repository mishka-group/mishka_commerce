# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.FeedsTest do
  use MishkaCommerce.Test.Case, async: true

  import Ecto.Query, only: [where: 2]
  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Storefront, only: [shop_pages: 1]

  alias MishkaCommerce.Catalogue.Photo
  alias MishkaCommerce.{Events, Repo}
  alias MishkaCommerce.Storefront.{Feeds, ProductFeed}
  alias MishkaCommerce.Test

  defmodule Broken do
    @moduledoc false
    use MishkaCommerce.Plugin.Feed,
      key: "test.broken",
      label: "Broken",
      summary: "Fails.",
      extension: "txt",
      content_type: "text/plain"

    @impl true
    def entry(_thing), do: raise("no")
  end

  defp named(world, name), do: hd(read(world, name, :texts)).name

  defp feed(world, key \\ "plain") do
    [row] = for {plugin, row} <- Feeds.all(site_id(world)), plugin.info().key == key, do: row
    row
  end

  defp built(world, key \\ "plain") do
    world
    |> feed(key)
    |> Ash.Changeset.for_update(:system_build, %{}, tenant: site_id(world), authorize?: false)
    |> Ash.update!()
  end

  defp body(world, key \\ "plain") do
    {:ok, %{body: body}} = Feeds.file(site_id(world), key)
    Enum.join(body)
  end

  test "a product with no page to link to is left out for that reason" do
    world = world() |> store(:plain) |> live(:mug)
    assert %{count: 0, left_out: %{"no_page" => 1}} = built(world)
  end

  test "the plain feed has what a guest finds, and nothing a visitor may not see" do
    world =
      world()
      |> store(:other)
      |> live(:theirs)
      |> store(:plain)
      |> shop_pages()
      |> live(:mug, variants: [%{price: "1250.50", cost: 1111}], tags: ["Secret tag"])
      |> live(:old)
      |> live(:bare)
      |> draft(:secret)
      |> person(:owner)

    Repo.delete_all(where(Photo, product_id: ^thing(world, :bare).id))

    MishkaCommerce.archive_product!(thing(world, :old), %{}, as(world))
    row = built(world)
    file = body(world)

    assert %{count: 1, left_out: %{"no_photo" => 1}, no_barcode: 1, failed: false} = row
    assert [%{"name" => name, "why" => "no_photo"}] = row.examples
    assert name == named(world, :bare)
    assert file =~ named(world, :mug)
    assert file =~ "1250.50"

    for word <- [named(world, :secret), named(world, :old), "Secret tag", "11.11"],
        do: refute(file =~ word)

    assert {_document, []} = file |> String.to_charlist() |> :xmerl_scan.string(quiet: true)
  end

  test "markup in a name stays text" do
    world = world() |> store(:plain) |> shop_pages()
    told = %{words(world, :mug) | name: "Mug & <b>\"co\"</b>"}
    world = live(world, :mug, texts: [told])
    built(world)
    assert body(world) =~ "<title>Mug &amp; &lt;b&gt;&quot;co&quot;&lt;/b&gt;</title>"
  end

  test "a product a plugin keeps back is in no feed" do
    world = world() |> store(:plain) |> shop_pages() |> live(:mug)

    Test.answer(store(world), Events.product_before_show(), fn _asked ->
      {:refuse, "Not here."}
    end)

    assert %{count: 0} = built(world)
    refute body(world) =~ named(world, :mug)
  end

  test "a feed is handed out only while it is on and built" do
    world = world() |> store(:plain) |> shop_pages() |> live(:mug) |> person(:owner)
    site_id = site_id(world)
    assert Feeds.file(site_id, "plain") == :error
    built(world)
    assert {:ok, _file} = Feeds.file(site_id, "plain")

    assert {:error, _forbidden} =
             Feeds.switch(Test.actor(store(world), []), site_id, "plain", false)

    assert {:ok, ["plain"]} =
             Feeds.switch(Test.actor(store(world), :owner), site_id, "plain", false)

    assert Feeds.file(site_id, "plain") == :error
    assert Feeds.file(site_id, "nobody") == :error
  end

  test "a feed whose plugin fails keeps the file it had" do
    world = world() |> store(:plain) |> plug_in(Broken) |> shop_pages() |> live(:mug)
    assert %{failed: true, version: nil} = built(world, "test.broken")
    assert Feeds.file(site_id(world), "test.broken") == :error

    first = built(world)
    second = built(world)
    assert first.version != second.version
    assert body(world) =~ named(world, :mug)
  end

  test "it is built when nobody built it, when it is asked for, and after a change once ten minutes went by" do
    world = world() |> store(:plain) |> shop_pages()
    opts = [tenant: site_id(world), authorize?: false]
    due? = fn -> feed(world).id in due(world) end

    assert due?.()
    built(world)
    refute due?.()

    :ok = Feeds.changed(site_id(world))
    refute due?.()
    MishkaCommerce.build_feed_now!(feed(world), opts)
    assert due?.()
  end

  test "a store whose admin page nobody opened has its feeds as soon as a product changes" do
    world = store(world(), :plain)
    opts = [tenant: site_id(world), authorize?: false]
    for row <- Ash.read!(ProductFeed, opts), do: Ash.destroy!(row, opts)
    assert due(world) == []
    :ok = Feeds.changed(site_id(world))
    assert [_the_plain_one | _] = due(world)
  end

  defp due(world) do
    trigger = AshOban.Info.oban_trigger(ProductFeed, :build)

    ProductFeed
    |> Ash.Query.for_read(:read, %{}, tenant: site_id(world), authorize?: false)
    |> Ash.Query.do_filter(trigger.where)
    |> Ash.read!()
    |> Enum.map(& &1.id)
  end
end
