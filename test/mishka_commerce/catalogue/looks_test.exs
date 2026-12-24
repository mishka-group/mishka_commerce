# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.LooksTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue
  import MishkaCommerce.Test.Sales, only: [snapshot: 2]
  import MishkaCommerce.Test.Stock, only: [stocked: 3]

  alias MishkaCmsCore.Runtime.Media
  alias MishkaCommerce.Catalogue.{Looks, Photo, ProductExport, Variant}
  alias MishkaCommerce.Orders.OrderLine
  alias MishkaCommerce.Stock.Shelf
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.Kinds.Voucher

  defmodule Autumn do
    use MishkaCommerce.Plugin.Palette,
      key: "looks_test.autumn",
      label: "Autumn",
      summary: "The colours of the season."

    @impl true
    def colors(_site_id), do: ["#8F6B4A", "red;position:fixed", "#8f6b4a", 7]
  end

  defmodule Failing do
    use MishkaCommerce.Plugin.Palette,
      key: "looks_test.failing",
      label: "Failing",
      summary: "Raises."

    @impl true
    def colors(_site_id), do: raise("no")
  end

  @glaze [%{name: "Glaze", values: ["Oat", "Moss"], looks: %{"Moss" => %{color: "#8F9F7C"}}}]

  defp shop, do: world() |> store(:kiln) |> person(:owner)
  defp mug(world, facts \\ []), do: draft(world, :mug, [options: @glaze, photos: []] ++ facts)

  defp look(world, name, values) do
    world
    |> variant(name, values)
    |> Ash.load!(:look, as(world))
    |> Map.fetch!(:look)
  end

  defp of_product(world, name),
    do: Ash.load!(refresh(world, name) |> thing(name), :look, as(world)).look

  test "a value's colour is its variants', on the product, the variant and the shelf alike" do
    world = shop() |> mug(icon: "cup")

    assert %{from: "option", color: "#8f9f7c", icon: "cup"} =
             look(world, :mug, %{"Glaze" => "Moss"})

    assert %{from: "palette", color: color} = look(world, :mug, %{"Glaze" => "Oat"})
    assert %{from: "palette", color: ^color} = of_product(world, :mug)

    shelves = Ash.read!(Shelf, [load: [:look]] ++ as(world))
    assert "#8f9f7c" in Enum.map(shelves, & &1.look.color)
  end

  test "the product's own colour stands for the values without one" do
    world = shop() |> mug(color: " #A05a42 ")
    assert %{from: "product", color: "#a05a42"} = look(world, :mug, %{"Glaze" => "Oat"})
    assert %{from: "option"} = look(world, :mug, %{"Glaze" => "Moss"})
  end

  test "an untouched product has the same colour each time, of the palette, and others have others" do
    world = Enum.reduce(1..12, shop(), &draft(&2, :"p#{&1}", photos: []))
    colors = for n <- 1..12, do: of_product(world, :"p#{n}").color
    assert colors == for(n <- 1..12, do: of_product(world, :"p#{n}").color)
    assert Enum.all?(colors, &(&1 in Looks.palette(site_id(world))))
    assert colors |> MapSet.new() |> MapSet.size() > 1
  end

  test "a plugin gives the palette, cleaned, and one that fails leaves Commerce's own" do
    own = Looks.palette(nil)
    world = shop() |> plug_in(Autumn)
    assert Looks.palette(site_id(world)) == ["#8f6b4a"]
    assert %{color: "#8f6b4a"} = world |> draft(:mug, photos: []) |> of_product(:mug)

    assert ExUnit.CaptureLog.capture_log(fn ->
             assert world() |> store(:tea) |> plug_in(Failing) |> site_id() |> Looks.palette() ==
                      own
           end) =~ "Failing"
  end

  test "a plugin's kind says the icon of its products" do
    world = shop() |> plug_in(Voucher) |> draft(:gift, kind: "voucher", photos: [])
    assert of_product(world, :gift).icon == Voucher.info().icon
  end

  test "a photo comes before the tile, and a picture thrown away leaves the tile" do
    world = shop()
    [one, two] = for _photo <- 1..2, do: picture(world)
    photos = [%{media_id: one, variant: %{"Glaze" => "Moss"}}, %{media_id: two}]
    world = draft(world, :mug, options: @glaze, photos: photos)

    assert %{from: "variant", photo: path} = look(world, :mug, %{"Glaze" => "Moss"})
    assert %{from: "photo", photo: other} = look(world, :mug, %{"Glaze" => "Oat"})
    assert path != other
    assert of_product(world, :mug).photo == path

    for id <- [one, two], do: throw_away(id, world)
    assert %{from: "option", photo: nil} = look(world, :mug, %{"Glaze" => "Moss"})
  end

  defp throw_away(id, world, action \\ :destroy) do
    Media
    |> Ash.get!(id, tenant: site_id(world), authorize?: false)
    |> Ash.destroy!(action: action, tenant: site_id(world), authorize?: false)
  end

  test "a value may have a picture of the library, and one from elsewhere is refused" do
    world = shop()
    mine = picture(world)
    glaze = fn id -> [%{name: "Glaze", values: ["Oat"], looks: %{"Oat" => %{media_id: id}}}] end
    world = draft(world, :mug, options: glaze.(mine), photos: [])
    assert %{from: "swatch", photo: "" <> _path} = look(world, :mug, %{"Glaze" => "Oat"})

    foreign = world() |> store(:other) |> picture()
    [%{id: id}] = read(world, :mug, :options)
    row = glaze.(foreign) |> hd() |> Map.put(:id, id)
    assert {:error, error} = save(world, :mug, %{content: %{options: [row]}})
    assert Exception.message(error) =~ "picture of this site's library"

    throw_away(mine, world)
    row = glaze.(mine) |> hd() |> Map.put(:id, id)
    assert {:ok, _saved} = save(world, :mug, %{content: %{options: [row]}})
    assert [%{looks: %{}}] = read(world, :mug, :options)
  end

  test "a hostile colour or icon is refused, wherever it is given" do
    world = shop() |> mug()
    [%{id: id}] = read(world, :mug, :options)
    css = "#8f9f7c;background:url(//evil.example)"

    for facts <- [
          %{color: css},
          %{color: "Moss"},
          %{icon: "<script>"},
          %{icon: "no-such-icon"},
          %{
            content: %{
              options: [
                %{id: id, name: "Glaze", values: ["Oat"], looks: %{"Oat" => %{color: css}}}
              ]
            }
          }
        ] do
      assert {:error, _refused} = save(world, :mug, facts)
    end
  end

  test "a save without looks keeps them, and one for a value that is not there is dropped" do
    world = shop() |> mug()
    [%{id: id}] = read(world, :mug, :options)
    moss = %{"color" => "#8f9f7c"}

    world = save!(world, %{id: id, name: "Finish", values: ["Oat", "Moss"]})
    assert [%{name: "Finish", looks: %{"Moss" => ^moss}}] = read(world, :mug, :options)

    world =
      save!(world, %{
        id: id,
        name: "Finish",
        values: ["Oat"],
        looks: %{"Moss" => moss, "Oat" => %{color: ""}}
      })

    assert [%{looks: looks}] = read(world, :mug, :options)
    assert looks == %{}
  end

  defp save!(world, row) do
    {:ok, saved} = save(world, :mug, %{content: %{options: [row]}})
    thing(world, :mug, saved)
  end

  test "a copy and the export carry it" do
    world = shop() |> mug(icon: "cup", color: "#a05a42")
    copy = MishkaCommerce.duplicate_product!(thing(world, :mug).id, as(world))
    assert %{icon: "cup", color: "#a05a42"} = copy
    assert [%{looks: %{"Moss" => %{"color" => "#8f9f7c"}}}] = read(world, copy, :options)

    csv = %{} |> ProductExport.stream(as(world)) |> Enum.to_list() |> IO.iodata_to_binary()
    assert csv =~ "#a05a42"
    assert csv =~ "#8f9f7c"
  end

  test "a longer list costs no query more" do
    world = shop() |> mug()

    read = fn world ->
      Test.queries(fn -> Ash.read!(Variant, [load: [:look]] ++ as(world)) end)
    end

    {_rows, few} = read.(world)
    more = Enum.reduce(1..5, world, &draft(&2, :"p#{&1}", options: @glaze))
    {rows, many} = read.(more)
    assert length(rows) == 12
    assert many <= few + 1
  end

  test "an order line keeps the look it was sold with, whatever the product becomes" do
    world = shop() |> live(:mug, options: @glaze, icon: "cup", price: 5000)
    world = stocked(world, {:mug, %{"Glaze" => "Moss"}}, 3)
    %{id: id, product_id: product_id} = variant(world, :mug, %{"Glaze" => "Moss"})

    line = %{
      reference: "one",
      name: "Mug",
      quantity: 1,
      unit: Money.new(:USD, 50),
      total: Money.new(:USD, 50),
      product_id: product_id,
      variant_id: id,
      option_values: %{"Glaze" => "Moss"}
    }

    bought = snapshot(world, lines: [line])
    order = MishkaCommerce.place_order_by_hand!(Ash.UUIDv7.generate(), bought, as(world))
    {:ok, _saved} = save(world, :mug, %{icon: "gift", color: "#111111"})

    assert [%{look: %{"icon" => "cup", "color" => "#8f9f7c", "photo" => "" <> _photo}}] =
             OrderLine
             |> Ash.read!(tenant: site_id(world), authorize?: false)
             |> Enum.filter(&(&1.order_id == order.id))
  end

  test "a live product whose picture was thrown away can still be saved, but none takes its last photo off" do
    world = shop() |> live(:mug, price: 2800)
    assert {:error, _refused} = save(world, :mug, %{content: %{photos: []}})

    [%{media_id: id}] = read(world, :mug, :photos)
    throw_away(id, world, :permanent_destroy)
    assert Ash.read!(Photo, tenant: site_id(world), authorize?: false) == []
    assert {:ok, %{type: "Cups"}} = save(world, :mug, %{type: "Cups", content: %{photos: []}})

    drafted = MishkaCommerce.unpublish_product!(refresh(world, :mug) |> thing(:mug), as(world))
    assert {:error, _refused} = MishkaCommerce.publish_product(drafted, %{}, as(world))
  end
end
