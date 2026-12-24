# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.FieldKindCase do
  @moduledoc """
  What every kind of custom field keeps (`MishkaCommerce.Plugin.FieldKind`), as one line:

      defmodule MyShop.ColourTest do
        use MishkaCommerce.Test.FieldKindCase,
          plugin: MyShop.Colour,
          value: "#5b57d6",
          wrong: "mauve",
          async: true
      end

  On top of what every plugin of Commerce keeps (`MishkaCommerce.Test.PluginCase`) it proves that:

    * a form can draw what it asks;
    * `value:` is kept as a plain value, reads as text, and is kept the same when it is saved again;
    * `wrong:` is refused with a sentence;
    * with the plugin off the field is gone from its records and the value stays, and both are back with it.
  """

  use ExUnit.CaseTemplate

  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.Custom.{Fields, Kinds}
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.Factory

  @drawn [:text, :number, :switch, :date, :choice]

  using opts do
    quote do: use(MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts]))
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"what it asks is something a form can draw", &drawn/1},
      {"a value is kept plain and reads as text, and a wrong one is refused", &kept/1},
      {"its fields leave and come back with it, and the values stay", &comes_back/1}
    ]
  end

  defp drawn(%{store: %{site: %{id: site_id}}} = checked) do
    field = field(checked)
    assert %{as: as} = Kinds.input(field, site_id, "en")
    assert as in @drawn
    assert Enum.any?(Kinds.all(site_id), &(&1.key == field.kind and &1.label != ""))
  end

  defp kept(%{value: value, store: %{site: %{id: site_id}}} = checked) do
    field = field(checked)
    assert {:ok, kept} = Kinds.cast(value, field, site_id)
    assert plain?(kept), "cast/3 answers a text, a whole number or a true or false"
    assert {:ok, ^kept} = Kinds.cast(kept, field, site_id)

    reader = %{language: "en", site_id: site_id, names: %{}}
    assert "" <> _words = Kinds.said(kept, field, reader)
    assert {:error, "" <> _why} = Kinds.cast(checked[:wrong] || %{}, field, site_id)
  end

  defp plain?(value), do: is_binary(value) or is_integer(value) or is_boolean(value)

  defp comes_back(
         %{plugin: plugin, value: value, store: %{site: %{id: site_id}} = store} = checked
       ) do
    %{key: key, kind: kind} = field(checked)
    content = %{texts: [%{language: Languages.primary(site_id), name: "Mug"}]}
    product = Factory.create!(store, Product, %{custom: %{key => value}, content: content})
    assert [%{key: ^key}] = in_the_shop(product, site_id)

    :ok = Test.switch!(store, plugin.__contract_values__().key, false)
    refute Kinds.known?(kind, site_id)
    assert in_the_shop(product, site_id) == []

    :ok = Test.switch!(store, plugin.__contract_values__().key, true)
    assert [%{key: ^key}] = in_the_shop(product, site_id)
  end

  defp in_the_shop(%{id: id} = product, site_id),
    do: [product] |> Fields.shown(:product, :shop, site_id, "en") |> Map.fetch!(id)

  defp field(%{plugin: plugin, store: %{site: %{id: site_id}} = store}) do
    :ok = Test.plug_in(store, plugin)
    kind = plugin.__contract_values__().key

    MishkaCommerce.add_field!(
      %{record: :product, name: "Added", kind: kind, places: [:editor, :shop]},
      tenant: site_id,
      authorize?: false
    )
  end
end
