# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Look do
  @moduledoc """
  What stands for a product, a variant or the value of an option in the shop: the one place it is chosen, for a card, a page and a
  feed alike. A product is its photo, a variant the photo of its own before the product's, and a value its name.

  It is a seam. The look all of Commerce shares, a colour or a picture the seller gives where there is no photo, comes in here
  and in the block `commerce-picture`, and nowhere else: neither makes one up.
  """

  @type picture :: %{picture: map(), alt: String.t()}

  @doc "The pictures of a product read with its photos, those of `variant` first. `name` is read out for one with no words of its own."
  @spec pictures([struct()], struct() | nil, String.t()) :: [picture()]
  def pictures(photos, variant, name) do
    {of_it, others} = Enum.split_with(photos, &(variant && &1.variant_id == variant.id))

    for %{picture: %{} = picture, alt: alt} <- of_it ++ others,
        do: %{picture: picture, alt: said(alt, name)}
  end

  @doc "The one picture of it, nil for one with no photo."
  @spec picture([struct()], struct() | nil, String.t()) :: picture() | nil
  def picture(photos, variant, name), do: photos |> pictures(variant, name) |> List.first()

  @doc "The value `value` of the option `option` as a buyer chooses it."
  @spec choice(String.t(), String.t()) :: %{value: String.t()}
  def choice(_option, value), do: %{value: value}

  defp said(alt, name) when alt in [nil, ""], do: name
  defp said(alt, _name), do: alt
end
