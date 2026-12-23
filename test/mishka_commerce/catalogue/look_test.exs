# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.LookTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Catalogue.Look

  doctest Look

  @facts %{
    color: nil,
    icon: nil,
    untouched: "#e6dcc8",
    usual: "box",
    main: nil,
    shared: nil,
    photos: %{},
    options: [
      {"Size", %{}},
      {"Glaze",
       %{"Moss" => %{color: "#8f9f7c", photo: nil}, "Ink" => %{color: nil, photo: "ink.jpg"}}}
    ]
  }

  defp of(facts, values \\ %{"Size" => "S", "Glaze" => "Moss"}),
    do: @facts |> Map.merge(Map.new(facts)) |> Look.of("v1", values)

  test "a photo of the variant comes first, then the product's, then its value's, then a tile" do
    assert %{from: "variant", photo: "v1.jpg"} =
             of(photos: %{"v1" => "v1.jpg"}, main: "main.jpg", shared: "main.jpg")

    assert %{from: "photo", photo: "main.jpg", color: "#8f9f7c"} = of(shared: "main.jpg")
    assert %{from: "swatch", photo: "ink.jpg", color: "#e6dcc8"} = of([], %{"Glaze" => "Ink"})
    assert %{from: "option", photo: nil, color: "#8f9f7c", icon: "box"} = of([])
    assert %{from: "product", color: "#111111"} = of([color: "#111111"], %{"Glaze" => "Oat"})
    assert %{from: "palette", color: "#e6dcc8", icon: "cup"} = of([icon: "cup"], nil)
  end

  test "a photo of another variant is the product's, and never this one's" do
    facts = %{@facts | main: "ink.jpg", photos: %{"v2" => "ink.jpg"}}
    assert %{from: "option", photo: nil} = Look.of(facts, "v1", %{"Glaze" => "Moss"})
    assert %{from: "photo", photo: "ink.jpg"} = Look.of(facts)
  end

  test "the icon is readable on every colour there is" do
    for red <- 0..255//17, green <- 0..255//17, blue <- 0..255//17 do
      color = "#" <> Base.encode16(<<red, green, blue>>, case: :lower)
      assert Look.contrast(color, Look.ink(color)) >= 3
    end
  end

  test "nothing but six digits is ever a colour" do
    for hostile <- [
          "red",
          "#12345",
          "#8f9f7c;position:fixed",
          "url(//evil.example)",
          "#8f9f7c\n;",
          "var(--x)",
          "",
          nil,
          12,
          %{}
        ] do
      assert Look.color(hostile) == :error
      assert {:error, _color, _message} = Look.color_field(:color, hostile)
    end

    assert {:error, _problems} =
             Look.builder(%{from: "option", color: "#fff;x", ink: "#ffffff", icon: "cup"})
  end

  test "a look is kept as data and read back, and what is no look is nothing" do
    look = of([])
    kept = look |> Look.keep() |> JSON.encode!() |> JSON.decode!()
    assert Look.kept(kept) == look
    assert Look.kept(look) == look
    assert Look.kept(%{kept | "color" => "red"}) == nil
    assert Look.kept(%{}) == nil
    assert Look.keep(nil) == nil
  end
end
