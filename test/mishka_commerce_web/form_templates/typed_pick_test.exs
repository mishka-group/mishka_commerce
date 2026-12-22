# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FormTemplates.TypedPickTest do
  use ExUnit.Case, async: true

  alias Ash.Domain.Info, as: DomainInfo
  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaGervaz.Resource.Info.Form

  test "every form with a search picker settles what was typed and not picked" do
    searching =
      for resource <- DomainInfo.resources(MishkaCommerce),
          fields = Form.fields(resource),
          Enum.any?(fields, &(Map.get(&1, :mode) in [:search, :search_multi])),
          do: resource

    assert MishkaCommerce.Store.CurrencyForm in searching

    for resource <- searching do
      assert %{
               relation: TypedPick.Relation,
               validation: TypedPick.Validation,
               submit: TypedPick.Submit
             } = Form.events(resource),
             "#{inspect(resource)} drops what is typed in its picker"
    end
  end
end
