# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.CollectionTextsTest do
  use MishkaCommerce.Test.TextsCase,
    plugin: MishkaCommerce.Catalogue.Hooks.CollectionTexts,
    async: true

  import MishkaCommerce.Test.World

  alias MishkaCommerce.Catalogue.Hooks.CollectionTexts

  test "a collection with no name in a language, or without its line there, is missing" do
    world = world() |> store(:kiln) |> person(:owner)
    id = site_id(world)

    make = fn facts ->
      MishkaCommerce.create_collection!(Map.merge(%{kind: :hand}, facts), as(world))
    end

    make.(%{name: "Gifts"})
    make.(%{name: "Mugs", texts: [%{language: "es", name: "Tazas"}]})
    make.(%{name: "Bowls", note: "Deep", texts: [%{language: "es", name: "Cuencos"}]})
    gone = make.(%{name: "Old"})
    MishkaCommerce.remove_collection!(gone, as(world))

    assert CollectionTexts.counts(id, ["en", "es"]) == %{"en" => {3, 3}, "es" => {1, 3}}

    assert [
             %{name: "Bowls", what: "The line under the name", state: :partly},
             %{name: "Gifts", what: "Name", state: :not_started}
           ] = CollectionTexts.missing(id, "es", 50)

    assert [_one] = CollectionTexts.missing(id, "es", 1)
  end
end
