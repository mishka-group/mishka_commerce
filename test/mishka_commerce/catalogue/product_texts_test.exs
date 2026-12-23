# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.ProductTextsTest do
  use MishkaCommerce.Test.TextsCase,
    plugin: MishkaCommerce.Catalogue.Hooks.ProductTexts,
    async: true

  import MishkaCommerce.Test.Catalogue, only: [draft: 3]
  import MishkaCommerce.Test.World

  alias MishkaCommerce.Catalogue
  alias MishkaCommerce.Catalogue.Hooks.ProductTexts
  alias MishkaCommerce.Dev.{Sample, Samples}
  alias MishkaCommerce.Store.Validations.NoAmounts

  test "the design's products are counted in both languages, and what is missing is named" do
    world = world() |> store(:kiln) |> person(:owner)
    id = site_id(world)
    refute NoAmounts.any?(id)

    Catalogue.Samples.run(%Sample{
      site_id: id,
      store: Samples.store("kiln"),
      people: %{},
      actor: person(world),
      now: DateTime.utc_now(),
      progress: fn _line -> :ok end
    })

    assert %{"en" => {10, 10}, "es" => {done, 10}} = ProductTexts.counts(id, ["en", "es"])
    missing = ProductTexts.missing(id, "es", 50)
    assert length(missing) == 10 - done
    assert [_one] = ProductTexts.missing(id, "es", 1)
    assert %{state: :partly, what: "Description"} = Enum.find(missing, &(&1.state == :partly))
    assert %{what: "Name and description"} = Enum.find(missing, &(&1.state == :not_started))

    assert NoAmounts.any?(id)

    assert {:error, refused} =
             MishkaCommerce.change_store_currency(profile(world), %{currency: "EUR"}, as(world))

    assert Exception.message(refused) =~ "has prices or orders in its currency"
  end

  test "a site that changed its main language is told of every product, each by the name it has" do
    world =
      world()
      |> store(:atelier, languages: ["en", "fr"])
      |> draft(:cup, texts: [%{language: "en", name: "Cup", description: "Deep"}])
      |> draft(:jug, texts: [%{language: "en", name: "Jug"}])
      |> speaks(["fr", "en"])

    id = site_id(world)
    assert ProductTexts.counts(id, ["fr", "en"]) == %{"fr" => {0, 2}, "en" => {2, 2}}

    assert [
             %{name: "Jug", what: "Name", state: :not_started},
             %{name: "Cup", what: "Name and description", state: :not_started}
           ] = ProductTexts.missing(id, "fr", 10)
  end
end
