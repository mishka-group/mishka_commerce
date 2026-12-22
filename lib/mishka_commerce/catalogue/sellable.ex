# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Sellable do
  @moduledoc """
  What a product needs before a buyer sees it: a name in the main language, a photo, a variant on sale, a
  price on each of those, and a kind the store has on.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{Kinds, Product}

  @doc """
  What the plugins are asked before the product goes live (`MishkaCommerce.Resources.Changes.Ask`). One that lacks
  something is refused with what it lacks, and nobody is asked.
  """
  @spec asked(Ash.Changeset.t(), term()) :: {:ok, %{product: struct()}} | {:error, [keyword()]}
  def asked(%{data: product}, _actor) do
    case missing(product) do
      [] -> {:ok, %{product: product}}
      missing -> {:error, missing}
    end
  end

  @doc "What is missing, each as the errors of a changeset: `[field:, message:]`. Nothing when it can be sold."
  @spec missing(struct()) :: [keyword()]
  def missing(%{id: id, site_id: site_id}) do
    product =
      Ash.get!(Product, id,
        load: [:texts, :photos, :variants],
        tenant: site_id,
        authorize?: false
      )

    on_sale = Enum.filter(product.variants, & &1.active)

    [
      {named?(product), :name, dgettext_noop("errors", "is needed in the store's main language")},
      {product.photos != [], :photos,
       dgettext_noop("errors", "need at least one before it goes live")},
      {on_sale != [], :variants, dgettext_noop("errors", "need at least one on sale")},
      {Enum.all?(on_sale, & &1.price_minor), :price_minor,
       dgettext_noop("errors", "is needed on every variant before it goes live")},
      {Kinds.known?(product.kind, site_id), :kind,
       dgettext_noop("errors", "needs a kind this store has on")}
    ]
    |> Enum.reject(&elem(&1, 0))
    |> Enum.map(fn {_met?, field, message} -> [field: field, message: message] end)
  end

  defp named?(%{texts: texts, site_id: site_id}) do
    main = hd(Languages.site(site_id))
    Enum.any?(texts, &(&1.language == main and &1.name not in [nil, ""]))
  end
end
