# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Items do
  @moduledoc """
  Products as the shop shows them (`MishkaCommerce.Storefront.Item`): the cards of a list, and the one of a page. All is read
  under the visitor's own policies, and a list of any length costs the same number of queries.

  A product is told in the first words it has of those the visitor reads (`MishkaCommerce.Storefront.Visitor`), so one with none in
  their language is shown in another and never left out. Its address there is that of those words.
  """

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.Helpers.OptionWords
  alias MishkaCommerce.Catalogue.{Photo, Product, ProductText, Variant}
  alias MishkaCommerce.Catalogue.Preparations.FirstText
  alias MishkaCommerce.Custom.Fields
  alias MishkaCommerce.Stock
  alias MishkaCommerce.Store.Helpers.ShopLanguages
  alias MishkaCommerce.Storefront.{Address, Filters, Item, Look, Price, Shown, Visitor, Words}

  @text [:id, :site_id, :product_id, :language, :name, :tagline, :slug]
  @card [:id, :site_id, :tax_kind, :count_stock, :sold_out_way, :kind, :icon, :color]
  @variant [
    :id,
    :site_id,
    :product_id,
    :sku,
    :price,
    :compare_at,
    :position,
    :option_values
  ]
  @best_first [:in_stock, :few_left, :pre_order, :tell_me, :sold_out]
  @photo [:id, :site_id, :product_id, :media_id, :variant_id, :alt, :position]

  ## In a list

  @doc "What a read of products selects for `cards/2`, and `loads/1` beside it."
  @spec selects() :: [atom()]
  def selects, do: @card

  @doc "What a read of products loads for `cards/2`, for this visitor."
  @spec loads(Visitor.t()) :: keyword()
  def loads(%Visitor{} = visitor) do
    texts = texts(visitor)
    [public_texts: texts, public_variants: Ash.Query.select(Variant, @variant)] ++ first_photo()
  end

  defp texts(%{reads: languages}),
    do:
      ProductText
      |> Ash.Query.new()
      |> FirstText.nearest_first(languages)
      |> Ash.Query.select(@text)

  @doc "What a read of products loads for the first photo of each and nothing more."
  @spec first_photo() :: keyword()
  def first_photo, do: [public_photos: Ash.Query.limit(photos(), 1)]

  defp photos do
    Photo
    |> Ash.Query.select(@photo)
    |> Ash.Query.sort([:position])
    |> Ash.Query.load(:picture)
  end

  @doc "The cards of products read with `loads/1`, in their order. One a plugin keeps back is left out."
  @spec cards([Product.t()], Visitor.t()) :: [Item.t()]
  def cards(products, %Visitor{} = visitor) do
    shown = Shown.keep(products, visitor)
    read = {notes(shown, visitor), looks(shown, visitor)}

    for %{public_texts: [text | _]} = product <- shown,
        do: product |> card(text, read, visitor) |> built()
  end

  defp notes([], _visitor), do: %{}

  defp notes(products, %{site_id: site_id}) do
    products |> Enum.flat_map(& &1.public_variants) |> Enum.map(& &1.id) |> Stock.notes(site_id)
  end

  defp looks(products, %{site_id: site_id}) do
    Look.of(
      Enum.reject(products, &Look.picture(&1.public_photos, nil, "")),
      site_id
    )
  end

  defp card(product, text, {notes, looks}, visitor) do
    note = best(product.public_variants, notes)

    %{
      id: product.id,
      name: text.name,
      tagline: text.tagline,
      href: Address.product(visitor, text.slug),
      photo: Look.picture(product.public_photos, nil, text.name),
      look: looks[product.id],
      price: Price.of(visitor, product.public_variants, product.tax_kind),
      note: note,
      stock: Words.stock(note),
      buy: buy(product.public_variants, note)
    }
  end

  defp best(variants, notes) do
    told = Enum.map(variants, &notes[&1.id])
    Enum.find(@best_first, :sold_out, &(&1 in told))
  end

  defp buy([%{id: id}], note), do: %{variant_id: id, way: Item.way(note)}
  defp buy(_several, note), do: %{way: Item.way(note)}

  defp built(facts) do
    {:ok, item} = Item.builder(facts)
    item
  end

  ## On its own page

  @doc """
  The product at `slug`, that of the first words the visitor reads of it, whole: `{:ok, item, product}`, or `:error` when the visitor may not see one
  there. `variant` is the id of the chosen one, as the address has it; the first that can be bought is chosen without it.
  """
  @spec page(Visitor.t(), String.t(), term()) :: {:ok, Item.t(), Product.t()} | :error
  def page(%Visitor{} = visitor, slug, variant) when is_binary(slug) do
    scope = Visitor.scope(visitor)

    with {:ok, %{product_id: id} = text} <-
           MishkaCommerce.public_product_text(visitor.language, slug, scope),
         {:ok, product} <- MishkaCommerce.public_product(id, [load: whole(visitor)] ++ scope),
         [product] <- Shown.keep([product], visitor) do
      item = product |> on_page(text, variant, visitor) |> built()
      {:ok, item, %{product | public_texts: [text]}}
    else
      _not_there -> :error
    end
  end

  def page(_visitor, _slug, _variant), do: :error

  @doc "What a read of products loads for one that is shown whole: `page/3` and a feed."
  @spec whole(Visitor.t()) :: list()
  def whole(%Visitor{} = visitor) do
    texts = texts(visitor)

    [
      on_shop: %{},
      public_options: [:swatches],
      public_texts: Ash.Query.select(texts, [:description | @text]),
      public_variants:
        Variant |> Ash.Query.select([:barcode | @variant]) |> Ash.Query.load(:on_shop),
      public_photos: photos(),
      public_parts: [public_part_variant: [public_product: [public_texts: texts]]]
    ]
  end

  @doc "Products read with `whole/1`, each with what is told of the stock of its variants. One with no words is left out."
  @spec told([Product.t()], Visitor.t()) :: [{Product.t(), map()}]
  def told(products, visitor) do
    notes = notes(products, visitor)
    for %{public_texts: [_ | _]} = product <- products, do: {product, notes}
  end

  @doc "One variant of a product read with `whole/1`: its price and the address of its picture."
  @spec sold(Product.t(), Variant.t(), Visitor.t()) :: %{
          price: Price.t() | nil,
          picture: String.t() | nil
        }
  def sold(product, variant, visitor) do
    %{
      price: Price.of(visitor, [variant], product.tax_kind),
      picture: Look.address(product.public_photos, product.public_options, variant)
    }
  end

  defp on_page(product, text, asked, visitor) do
    variants = product.public_variants
    notes = notes([product], visitor)
    chosen = chosen(variants, asked, notes)
    note = chosen && notes[chosen.id]
    photos = Look.pictures(product.public_photos, chosen, text.name)

    %{
      id: product.id,
      name: text.name,
      tagline: text.tagline,
      href: Address.product(visitor, text.slug),
      photo: List.first(photos),
      look: if(photos == [], do: Look.of_variant(product.id, chosen, visitor.site_id)),
      price: Price.of(visitor, List.wrap(chosen), product.tax_kind),
      note: note || :sold_out,
      stock: Words.stock(note || :sold_out),
      buy: %{variant_id: chosen && chosen.id, way: Item.way(note)},
      page: %{
        description: paragraphs(text.description),
        photos: photos,
        sku: chosen && chosen.sku,
        barcode: chosen && chosen.barcode,
        ship_by: ship_by(product, note),
        options: options(product, chosen, notes, text, visitor),
        parts: parts(product.public_parts, visitor),
        facts: facts(product, chosen, visitor)
      }
    }
  end

  defp facts(product, chosen, %{site_id: site_id, language: language}) do
    fields = Filters.known(site_id)
    of_product = Fields.on_shop([product], :product, fields, site_id, language)
    of_variant = Fields.on_shop(List.wrap(chosen), :variant, fields, site_id, language)

    for {_id, facts} <- Enum.concat(of_product, of_variant),
        fact <- facts,
        do: Map.take(fact, [:key, :name, :said, :href])
  end

  defp chosen(variants, asked, notes) do
    Enum.find(variants, &(&1.id == asked)) ||
      Enum.find(variants, List.first(variants), &(Item.way(notes[&1.id]) != :none))
  end

  defp paragraphs(nil), do: []

  defp paragraphs(text) do
    text |> String.split(~r/\R{2,}/) |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == ""))
  end

  defp ship_by(%{pre_order_ship_by: %Date{} = day}, :pre_order), do: Localized.date(day)
  defp ship_by(_product, _note), do: nil

  defp options(product, chosen, notes, text, visitor) do
    languages = option_languages(visitor, text)

    for %{name: name, values: values} = option <- product.public_options do
      words = OptionWords.in_language(option, languages)

      sold =
        Enum.filter(values, fn value ->
          Enum.any?(product.public_variants, &has?(&1, name, value))
        end)

      now = chosen && chosen.option_values[name]

      %{
        name: words.name,
        chosen: words.values[now],
        values:
          for value <- sold do
            option
            |> value(value, now, {product, chosen, notes, text, visitor})
            |> Map.put(:value, words.values[value])
          end
      }
    end
  end

  defp option_languages(%{site_id: site_id, language: language}, text) do
    site_id
    |> ShopLanguages.to_read(language)
    |> Enum.drop_while(&(&1 != text.language))
    |> OptionWords.up_to(Languages.primary(site_id))
  end

  defp has?(%{option_values: values}, name, value), do: values[name] == value

  defp value(%{name: name} = option, value, now, {product, chosen, notes, text, visitor}) do
    with_it = Enum.filter(product.public_variants, &has?(&1, name, value))
    wanted = Map.put((chosen && chosen.option_values) || %{}, name, value)
    leads_to = Enum.find(with_it, List.first(with_it), &(&1.option_values == wanted))

    option
    |> Look.choice(value)
    |> Map.merge(%{
      chosen?: value == now,
      gone?: Enum.all?(with_it, &(Item.way(notes[&1.id]) == :none)),
      href: variant_href(visitor, text.slug, leads_to.id)
    })
  end

  defp variant_href(visitor, slug, id) do
    visitor.site_id
    |> Address.plain("commerce:product", visitor.language, %{"slug" => slug})
    |> Address.with_params(Map.put(Address.currency(visitor), "variant", id))
  end

  defp parts(parts, visitor) do
    for %{quantity: quantity, public_part_variant: %{public_product: %{public_texts: [text | _]}}} <-
          parts,
        do: %{name: text.name, quantity: quantity, href: Address.product(visitor, text.slug)}
  end
end
