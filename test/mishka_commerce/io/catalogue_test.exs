# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.CatalogueTest do
  @moduledoc """
  A whole catalogue goes into an empty store, its pictures fetched from the addresses in the file.

  Two files are compared cell by cell, and what is not alike is listed as `{column, before, after}`.

  Not async: the folder of the media library and the options of the core's `SafeFetch` are config of the node.
  """
  use MishkaCommerce.Test.Case, async: false

  import MishkaCommerce.Test.{Catalogue, Custom, Io, Stock}

  alias MishkaCmsCore.Runtime.SafeFetch

  @moduletag :tmp_dir
  @glaze [%{name: "Glaze", values: ["Oat", "Moss"]}]
  @png Base.decode64!(
         "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="
       )
  @own ~w(id on_shelf to_sell pictures)

  @keeper ["admin:dashboard:commerce:*", "admin:dashboard:runtime:media"]

  setup %{tmp_dir: folder} do
    asked = self()

    Application.put_env(:mishka_cms_core, :media_static_dir, folder)

    Application.put_env(:mishka_cms_core, SafeFetch,
      resolver: fn _host -> {:ok, [{93, 184, 216, 34}]} end,
      req_options: [plug: &picture(&1, asked)]
    )

    on_exit(fn ->
      Application.delete_env(:mishka_cms_core, :media_static_dir)
      Application.delete_env(:mishka_cms_core, SafeFetch)
    end)

    %{world: world() |> store(:kiln, languages: ["en", "es"]) |> person(:keeper, @keeper)}
  end

  defp picture(conn, asked) do
    send(asked, {:asked, conn.request_path})

    conn
    |> Plug.Conn.put_resp_content_type("image/png")
    |> Plug.Conn.send_resp(200, @png)
  end

  test "an empty store gets the same catalogue", %{world: world} do
    fields = fn world ->
      world
      |> field(:clay, kind: "choice", choices: ["Stoneware", "Porcelain"])
      |> field(:batch, record: :variant, kind: "number")
    end

    words = [
      Map.put(words(world, :mug), :tagline, "Holds 300 ml"),
      %{language: "es", name: "Taza", tagline: "De 300 ml"}
    ]

    world =
      world
      |> fields.()
      |> live(:mug, options: @glaze, price: 2800, texts: words)
      |> live(:tray, price: "12.50")
      |> collection(:gifts, products: [:tray, :mug])
      |> fills(:mug, %{"custom.clay" => "Porcelain"})
      |> stocked({:mug, %{"Glaze" => "Oat"}}, 4)

    products = exported(world, "products")
    collections = exported(world, "collections")

    empty =
      world |> store(:mill, languages: ["en", "es"]) |> person(:keeper, @keeper) |> fields.()

    public = products |> String.replace("http://", "https://") |> String.replace(".jpg", ".png")
    run = imported(empty, "products", public)
    assert {problems(run, empty), run.added} == {[], 3}
    run = imported(empty, "collections", collections)
    assert {problems(run, empty), run.read} == {[], 1}

    assert products =~ "Taza"
    assert differences(products, exported(empty, "products")) == []

    assert differences(collections, exported(empty, "collections")) == []
  end

  test "a try fetches no picture, and one that cannot be had is named with its row", %{
    world: world
  } do
    text = "name,price,pictures\r\nMug,28.00,https://shop.example/mug.png\r\nVase,1.00,mug\r\n"
    run = imported(world, "products", text, try: true)
    assert [{3, "pictures", _words}] = problems(run, world)
    assert %{added: 1} = run
    refute_received {:asked, _path}

    assert %{added: 1} = imported(world, "products", text)
    assert_received {:asked, "/mug.png"}
  end

  test "who may not add to the media library is told so", %{world: world} do
    world = person(world, :clerk, ["admin:dashboard:commerce:catalogue"])
    text = "name,price,pictures\r\nMug,28.00,https://shop.example/mug.png\r\n"
    run = imported(world, "products", text)
    assert [{2, "pictures", words}] = problems(run, world)
    assert words =~ "media library"
  end

  defp differences(before, now) do
    {before, now} = {in_order(before), in_order(now)}
    assert length(before) == length(now)

    for {row, other} <- Enum.zip(before, now),
        {column, cell} <- row,
        column not in @own,
        other[column] != cell,
        do: {column, cell, other[column]}
  end

  defp in_order(csv), do: csv |> rows() |> Enum.sort_by(&{&1["name"], &1["sku"]})
end
