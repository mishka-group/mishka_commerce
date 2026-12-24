# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Look do
  @moduledoc """
  What stands for a product, a variant or the value of an option in the shop, of the one look all of Commerce shares
  (`MishkaCommerce.Catalogue.Look`): a photo where there is one, with its words and in the size the page needs, and the look of the
  catalogue where there is none.

  A photo of one variant is never shown for another, so a buyer of Moss does not see Ink.
  """

  alias MishkaCommerce.Catalogue.{Look, Looks}

  @type picture :: %{picture: map(), alt: String.t()}
  @type swatch :: %{color: String.t() | nil, photo: String.t() | nil}

  @doc """
  The pictures of a product read with its photos. With a `variant` its own come first and those of another last, and there are
  none when only another has one. `name` is read out for one with no words of its own.
  """
  @spec pictures([struct()], struct() | nil, String.t()) :: [picture()]
  def pictures(photos, nil, name), do: drawn(photos, name)

  def pictures(photos, variant, name) do
    case photos |> fitting(variant) |> drawn(name) do
      [] -> []
      fitting -> fitting ++ drawn(photos -- fitting(photos, variant), name)
    end
  end

  @doc "The one picture of it, nil for one with no photo."
  @spec picture([struct()], struct() | nil, String.t()) :: picture() | nil
  def picture(photos, variant, name), do: photos |> pictures(variant, name) |> List.first()

  defp fitting(photos, %{id: id}) do
    {own, others} = Enum.split_with(photos, &(&1.variant_id == id))
    own ++ Enum.filter(others, &is_nil(&1.variant_id))
  end

  defp drawn(photos, name) do
    for %{picture: %{} = picture, alt: alt} <- photos,
        do: %{picture: picture, alt: said(alt, name)}
  end

  defp said(alt, name) when alt in [nil, ""], do: name
  defp said(alt, _name), do: alt

  @doc "The looks of these products, by their id, for those with no photo. It reads as the system: who may see them was asked before."
  @spec of([struct()], String.t()) :: %{String.t() => Look.t()}
  def of([], _site_id), do: %{}

  def of(products, site_id),
    do:
      products
      |> Looks.of_products(site_id)
      |> Map.new(fn {id, facts} -> {id, Look.of(facts)} end)

  @doc "The look of the variant `variant` of the product `id`, the product's own with none."
  @spec of_variant(String.t(), struct() | nil, String.t()) :: Look.t()
  def of_variant(id, variant, site_id) do
    %{^id => facts} = Looks.facts([id], site_id)
    if variant, do: Look.of(facts, variant.id, variant.option_values), else: Look.of(facts)
  end

  @doc "The value `value` of an option read with its `swatches`, as a buyer chooses it: its word, and its colour or picture if it has one."
  @spec choice(struct(), String.t()) :: %{value: String.t(), swatch: swatch() | nil}
  def choice(%{swatches: swatches}, value), do: %{value: value, swatch: swatches[value]}

  @doc "The address of the picture of a variant, for who reads no page: its photo, else that of what was chosen for it."
  @spec address([struct()], [struct()], struct()) :: String.t() | nil
  def address(photos, options, %{option_values: values} = variant) do
    case picture(photos, variant, "") do
      %{picture: %{relative_path: path}} -> path
      nil -> Enum.find_value(options, &get_in(&1.swatches, [values[&1.name], :photo]))
    end
  end
end
