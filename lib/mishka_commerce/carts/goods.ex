# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Goods do
  @moduledoc """
  The lines of a cart as they are sold at this moment, in the words of its visitor: at the price of now, with what stands in the way of
  buying one. How many queries it takes does not go by how many lines there are.

  A plugin of `commerce:cart:before_add` is asked about each line whenever the cart is priced, so its price and its rule hold as long as it says
  so, and what it said before is written nowhere. It answers `unit_price` with an amount of the store's currency, or a sentence that keeps
  the line from being bought.

  It asks plugins, so it runs outside a transaction.
  """

  require Ash.Query

  alias MishkaCommerce.{Amount, Events, PluginRun, Stock}
  alias MishkaCommerce.Carts.{Who, Words}
  alias MishkaCommerce.Catalogue.{Kinds, ProductText, Variant}
  alias MishkaCommerce.Catalogue.Preparations.FirstText
  alias MishkaCommerce.Plugin.ProductKind.Sold
  alias MishkaCommerce.Storefront.{Address, Shown, Visitor}

  @typedoc """
  A line: the names of `MishkaCommerce.Carts.Snapshot`, and `href`, `look`, `was` (what one cost as it was put in, when that is another
  price) and `trouble`, the sentence that keeps it from being bought.
  """
  @type line :: map()

  @doc "The lines of `wanted`, each with a `variant_id`, a `quantity` and what the row of a cart says besides. One that is gone has no `unit`."
  @spec lines([map()], Who.t(), keyword()) :: [line()]
  def lines(wanted, who, opts \\ [])
  def lines([], _who, _opts), do: []

  def lines(wanted, %Who{site_id: site_id, visitor: visitor} = who, opts) do
    sold = on_sale(Enum.map(wanted, & &1.variant_id), visitor)
    lines = Enum.map(wanted, &line(&1, sold[&1.variant_id], who))
    there = Enum.reject(lines, &gone?/1)
    short = Stock.lacking(there, site_id, opts)

    for line <- lines do
      if is_nil(line.trouble) and line.variant_id in short,
        do: %{line | trouble: Words.said(:short)},
        else: line
    end
  end

  @doc "Whether a line is of something that is not sold any more."
  @spec gone?(line()) :: boolean()
  def gone?(%{unit: unit}), do: is_nil(unit)

  defp on_sale(ids, %{site_id: site_id} = visitor) do
    seen = ids |> MishkaCommerce.public_variants!(Visitor.scope(visitor)) |> Enum.map(& &1.id)

    texts =
      ProductText
      |> Ash.Query.new()
      |> FirstText.nearest_first(visitor.reads)
      |> Ash.Query.select([:id, :site_id, :product_id, :language, :name, :slug])

    variants =
      Variant
      |> Ash.Query.filter(id in ^seen)
      |> Ash.Query.load([
        :look,
        options_label: %{language: visitor.language},
        product: [public_texts: texts]
      ])
      |> Ash.read!(tenant: site_id, authorize?: false)

    shown =
      variants |> Enum.map(& &1.product) |> Enum.uniq_by(& &1.id) |> Shown.keep(visitor)

    ids = for %{id: id, public_texts: [_ | _]} <- shown, do: id
    for variant <- variants, variant.product_id in ids, into: %{}, do: {variant.id, variant}
  end

  defp line(wanted, nil, _who) do
    %{
      reference: wanted.variant_id,
      variant_id: wanted.variant_id,
      name: Map.get(wanted, :name) || Words.said(:something),
      variant_name: nil,
      quantity: wanted.quantity,
      unit: nil,
      was: nil,
      look: nil,
      href: nil,
      trouble: Words.said(:gone)
    }
  end

  defp line(wanted, %{product: product} = variant, who) do
    %{public_texts: [text | _]} = product
    sold = Sold.of(product, variant, text.name)
    {unit, refused} = asked(wanted, variant, who)
    nothing = Money.zero(unit)

    %{
      reference: variant.id,
      product_id: product.id,
      variant_id: variant.id,
      name: text.name,
      variant_name: blank(variant.options_label),
      sku: variant.sku,
      kind: product.kind,
      quantity: wanted.quantity,
      unit: unit,
      discount: nothing,
      tax: nothing,
      total: Money.mult!(unit, wanted.quantity),
      weight_grams: variant.weight_grams,
      delivered: Kinds.needs_delivery?(sold),
      option_values: variant.option_values,
      product_data: product.kind_data,
      variant_data: variant.kind_data,
      custom: Map.get(wanted, :custom) || %{},
      look: variant.look,
      href: Address.product(who.visitor, text.slug),
      was: was(wanted, unit),
      trouble: refused || not_sold(sold, wanted.quantity)
    }
  end

  defp blank(""), do: nil
  defp blank(text), do: text

  defp was(%{price: %Money{currency: own} = was}, %{currency: own} = unit),
    do: if(Amount.same?(was, unit), do: nil, else: was)

  defp was(_first_time, _unit), do: nil

  defp not_sold(sold, quantity) do
    case Kinds.can_sell(sold, quantity) do
      :ok -> nil
      {:refuse, sentence} -> sentence
    end
  end

  defp asked(wanted, %{price: price} = variant, who) do
    payload = %{
      product_id: variant.product_id,
      variant_id: variant.id,
      quantity: wanted.quantity,
      unit_price: price,
      user_id: who.user && who.user.id
    }

    case PluginRun.ask(Events.cart_before_add(), payload, who.site_id) do
      {:ok, %{unit_price: said}} -> {own(Amount.held(said), price), nil}
      {:refuse, sentence} -> {price, sentence}
    end
  end

  defp own(%Money{currency: currency} = said, %{currency: currency} = price),
    do: if(Money.negative?(said), do: price, else: Amount.round(said))

  defp own(_no_amount_of_the_store, price), do: price
end
