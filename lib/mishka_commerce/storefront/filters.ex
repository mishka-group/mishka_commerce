# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Filters do
  @moduledoc """
  What narrows a list of the shop, as the store chose it (`commerce.storefront.filters`): `"price"`, `"in_stock"`, and an option
  of its products by its name, `"option:Size"`. A store that never chose has the price, the stock and the option most of its
  products have.

  `of/1` is what the form of a list draws: each filter with its choices. The options and their values are the same for every
  visitor and change seldom, so they are kept in memory (`MishkaCommerce.Storefront.Kept`), read from the newest five thousand. An address names an option and a value by
  what they are in the main language, whatever the visitor reads. A word two products say in two ways is that of the newest.
  """

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.Helpers.{CollectionWords, OptionWords}
  alias MishkaCommerce.Catalogue.OptionType
  alias MishkaCommerce.Settings
  alias MishkaCommerce.Store.Helpers.ShopLanguages
  alias MishkaCommerce.Storefront.{Kept, Visitor}

  @setting "commerce.storefront.filters"
  @first "option"
  @most_read 5_000
  @most_values 60

  @doc "The filters the store offers: `price`, `in_stock`, `option:<name>`."
  @spec offered(String.t()) :: [String.t()]
  def offered(site_id) do
    @setting
    |> Settings.get(site_id)
    |> Enum.flat_map(fn
      @first -> for {name, _values} <- Enum.take(options(site_id), 1), do: "option:" <> name
      chosen -> [chosen]
    end)
  end

  @doc "The options to choose from in a list, each with its values, in the order the store has them, and in the words of the visitor."
  @spec of(Visitor.t()) :: [
          %{
            name: String.t(),
            label: String.t(),
            values: [%{value: String.t(), label: String.t()}]
          }
        ]
  def of(%Visitor{site_id: site_id, language: language}) do
    all = Map.new(kept(site_id), &{&1.name, &1})

    languages =
      site_id |> ShopLanguages.to_read(language) |> OptionWords.up_to(Languages.primary(site_id))

    for "option:" <> name <- offered(site_id), option = all[name] do
      words = OptionWords.in_language(option, languages)
      values = Enum.map(option.values, &%{value: &1, label: words.values[&1]})
      %{name: name, label: words.name, values: values}
    end
  end

  @doc "Every option of the live products with its values, the one most products have first."
  @spec options(String.t()) :: [{String.t(), [String.t()]}]
  def options(site_id), do: Enum.map(kept(site_id), &{&1.name, &1.values})

  defp kept(site_id), do: Kept.of(site_id, :options, fn -> counted(site_id) end)

  defp counted(site_id) do
    OptionType
    |> Ash.Query.for_read(:public_read, %{}, tenant: site_id)
    |> Ash.Query.select([:id, :site_id, :name, :values, :texts])
    |> Ash.Query.unset(:sort)
    |> Ash.Query.sort(id: :desc)
    |> Ash.Query.limit(@most_read)
    |> Ash.read!()
    |> Enum.group_by(& &1.name)
    |> Enum.sort_by(fn {name, options} -> {-length(options), name} end)
    |> Enum.map(fn {name, options} ->
      %{name: name, values: values(options), texts: texts(options)}
    end)
  end

  defp values(options),
    do: options |> Enum.flat_map(& &1.values) |> Enum.uniq() |> Enum.take(@most_values)

  defp texts(options) do
    options
    |> Enum.flat_map(& &1.texts)
    |> Enum.group_by(&CollectionWords.language/1)
    |> Enum.map(fn {language, texts} ->
      %{
        language: language,
        name: Enum.find_value(texts, &CollectionWords.word(&1, :name)),
        values:
          texts |> Enum.reverse() |> Enum.reduce(%{}, &Map.merge(&2, OptionWords.values(&1)))
      }
    end)
  end
end
