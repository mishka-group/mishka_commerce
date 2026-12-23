# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.PicturesTest do
  @moduledoc "A page of the admin loads a small file of a photo, and never the one that was uploaded."

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Catalogue.ProductCards

  @photo "/uploads/0b5fd6c0-1c55-4b8e-9a43-0d3e1f6a8c11/media/shop/mug.jpg"

  defp swatch(facts), do: render_component(&Components.swatch/1, facts)

  test "a tile takes the size it is drawn in" do
    assert swatch(photo: @photo, size: 40) =~ "/variants/shop/mug.jpg/tiny.webp"
    assert swatch(photo: @photo, size: 64) =~ "/variants/shop/mug.jpg/thumb.webp"
    assert swatch(photo: @photo, size: nil) =~ "/variants/shop/mug.jpg/thumb.webp"
    assert swatch(photo: "/images/kiln.svg", size: 40) =~ ~s(src="/images/kiln.svg")
    refute swatch(photo: nil, size: 40) =~ "<img"
  end

  test "the photos of a product are offered in several widths" do
    picture = %{relative_path: @photo, dimensions: %{width: 4000, height: 3000}, placeholder: nil}
    photos = [%{picture: picture, alt: "A mug"}, %{picture: nil, alt: nil}]
    html = render_component(&ProductCards.photos/1, product: %{photos: photos})

    assert html =~ "srcset=" and html =~ ~s(alt="A mug") and html =~ ~s(width="4000")
    refute html =~ "/media/shop/mug.jpg"
  end
end
