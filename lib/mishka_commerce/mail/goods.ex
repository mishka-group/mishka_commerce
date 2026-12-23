# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Goods do
  @moduledoc "The products of an email as a visitor sees them (`MishkaCommerce.Storefront.Items`), read as nobody in particular."

  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.Storefront.{Items, Visitor}

  @doc "One product in the words and the prices of `language`, or nil when a visitor may not see it."
  @spec product(String.t(), String.t(), String.t()) :: struct() | nil
  def product(id, language, site_id), do: card(%{among: [id]}, language, site_id)

  @doc "The newest product of the shop, or nil."
  @spec newest(String.t(), String.t()) :: struct() | nil
  def newest(language, site_id), do: card(%{order: :newest}, language, site_id)

  defp card(which, language, site_id) do
    case Visitor.of(site_id, language) do
      nil ->
        nil

      visitor ->
        Product
        |> Ash.Query.for_read(
          :public_shelf,
          Map.put(which, :language, visitor.language),
          Visitor.scope(visitor)
        )
        |> Ash.Query.load(Items.loads(visitor))
        |> Ash.Query.limit(1)
        |> Ash.read!()
        |> Items.cards(visitor)
        |> List.first()
    end
  end
end
