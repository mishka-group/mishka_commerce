# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.VariantRowTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Catalogue.Look
  alias MishkaCommerceWeb.Parts.Catalogue.VariantRow

  defp tile(from) do
    look = %Look{from: from, photo: "/mug.png", color: "#8f9f7c", ink: "#4a463c", icon: "cup"}
    VariantRow.tile(%{listed: %{look: look}})
  end

  test "a variant shows its own picture, and its colour in place of the photo they all share" do
    assert %{photo: "/mug.png"} = tile("variant")
    assert %{photo: "/mug.png"} = tile("swatch")
    assert %{photo: nil, color: "#8f9f7c"} = tile("photo")
  end
end
