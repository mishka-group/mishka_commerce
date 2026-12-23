# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.LanguageTest do
  @moduledoc "A language is kept under one code, however it was typed."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers
  import MishkaCommerce.Test.Catalogue

  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Resources.Types.Language
  alias MishkaCommerce.Stock.BackInStockRequest

  defp shop, do: world() |> store(:kiln, languages: ["en", "pt-BR"]) |> person(:owner)

  test "of a customer" do
    assert thing(customer(shop(), :ann, language: "PT_br"), :ann).language == "pt-BR"
  end

  test "of an order and of a request to be told" do
    for resource <- [Order, BackInStockRequest] do
      assert %{type: Language} = Ash.Resource.Info.attribute(resource, :language)
    end

    for {typed, kept} <- [{"zh_hant", "zh-Hant"}, {"iw", "he"}, {"klingon!", "klingon!"}] do
      assert Ash.Type.cast_input(Language, typed, Language.subtype_constraints()) == {:ok, kept}
    end
  end

  test "of a text of a collection, so who reads pt-BR finds it" do
    world =
      collection(shop(), :gifts, name: "Gifts", texts: [%{language: "PT_br", name: "Presentes"}])

    assert [%{"language" => "pt-BR", "name" => "Presentes"}] = thing(world, :gifts).texts
  end
end
