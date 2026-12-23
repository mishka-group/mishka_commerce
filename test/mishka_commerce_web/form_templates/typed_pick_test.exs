# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FormTemplates.TypedPickTest do
  use ExUnit.Case, async: true

  alias Ash.Domain.Info, as: DomainInfo
  alias MishkaCommerce.Catalogue.{Collection, Product}
  alias MishkaCommerceWeb.FormTemplates.{Chosen, TypedPick}
  alias MishkaCommerceWeb.Parts.Catalogue.{CollectionForms, Editor}
  alias MishkaGervaz.Resource.Info.Form

  # Handlers of a form's own that settle its pickers too, each with a page test.
  @own %{
    Product => %{
      relation: Editor.Picks,
      validation: Editor.Validation,
      submit: Editor.Submit
    },
    Collection => %{
      relation: TypedPick.Relation,
      validation: TypedPick.Validation,
      submit: CollectionForms.Submit
    }
  }

  test "every form with a search picker settles what was typed and not picked" do
    searching =
      for resource <- DomainInfo.resources(MishkaCommerce),
          fields = Form.fields(resource),
          Enum.any?(fields, &(Map.get(&1, :mode) in [:search, :search_multi])),
          do: resource

    assert MishkaCommerce.Store.CurrencyForm in searching

    stock = %{
      relation: TypedPick.Relation,
      validation: TypedPick.Validation,
      submit: TypedPick.Submit
    }

    for resource <- searching do
      handlers = Map.take(Form.events(resource), [:relation, :validation, :submit])

      assert handlers in [Map.get(@own, resource, stock), %{stock | submit: Chosen.Submit}],
             "#{inspect(resource)} drops what is typed in its picker"
    end
  end
end
