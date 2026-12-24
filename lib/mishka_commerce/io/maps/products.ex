# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Maps.Products do
  @moduledoc """
  The products as rows, one for each variant. The id and the name of the product are on each of its rows, so a sorted file still says
  whose variant a row is; what else is the product's own is on the first, and read from whichever row has it.

    * **A product is found** by its id, else by a SKU of its rows, else by its address. One that is not found is new.
    * **No variant is ever taken off**: a row that is not in the file says nothing.
    * **A picture is an address** (`MishkaCommerce.Io.Pictures`), a collection its name. A collection the store does not have yet is made,
      kept by hand. Those that fill themselves are not in the cell: they find the product by their rules.
    * **A set and the products beside it** are named by a SKU, which may come later in the file.
    * **An empty cell clears**, but for what a product always has, such as its kind: that stays as it is.
    * **Stock is only for reading** here. It has a file of its own (`MishkaCommerce.Io.Maps.Stock`), which says who counted it.
  """

  @behaviour MishkaCommerce.Io.Mapping

  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCommerce.Io.Cells, only: [json: 1, money: 1, plain: 1, yes_no: 1, joined: 1]
  import MishkaCommerce.Io.Mapping, only: [column: 2, column: 3]

  require Ash.Query

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{Collection, Looks, Product, ProductText, Variant}
  alias MishkaCommerce.Catalogue.Helpers.Stores
  alias MishkaCommerce.Io.{Cells, Mapping, OwnFields, Pictures, Same, Wrong}

  @texts [:tagline, :description, :slug, :seo_title, :seo_description]
  @options 1..3
  @load [
    :texts,
    :options,
    :collections,
    photos: [:picture],
    variants: [:listed],
    parts: [part_variant: [:sku]],
    related: [related_product: [variants: [:sku]]]
  ]

  @impl true
  def key, do: "products"

  @impl true
  def label, do: gettext("Products")

  @impl true
  def permissions, do: ["admin:dashboard:commerce:catalogue", "admin:api:commerce:catalogue"]

  @impl true
  def find_by, do: [{gettext("SKU"), "sku"}, {gettext("Address"), "address"}]

  @impl true
  def columns(site_id), do: of_product(site_id) ++ of_variant(site_id)

  defp of_product(site_id) do
    [
      column("id", gettext("Id")),
      column("name", gettext("Name")),
      column("status", gettext("Status")),
      column("type", gettext("Type")),
      column("collections", gettext("Collections")),
      column("tags", gettext("Tags")),
      column("pictures", gettext("Pictures")),
      column("picture_texts", gettext("Texts of the pictures")),
      column("tagline", gettext("Tagline")),
      column("description", gettext("Description")),
      column("address", gettext("Address")),
      column("seo_title", gettext("Title for search engines")),
      column("seo_description", gettext("Text for search engines"))
    ] ++
      in_others(site_id) ++
      [
        column("option_words", gettext("Options in other languages")),
        column("kind", gettext("Kind")),
        column("icon", gettext("Icon")),
        column("color", gettext("Colour")),
        column("tax_kind", gettext("Taxed as")),
        column("customs_code", gettext("Customs code")),
        column("count_stock", gettext("Stock is counted"), :yes_no),
        column("sold_out_way", gettext("When it is sold out")),
        column("pre_order_ship_by", gettext("A pre-order ships by")),
        column("pre_order_cap", gettext("Most units ordered ahead"), :number),
        column("parts", gettext("Parts of a set")),
        column("set_price_way", gettext("Price of a set")),
        column("set_percent_off", gettext("Percent off the parts"), :number),
        column("related_way", gettext("Who picks what is beside it")),
        column("related", gettext("Products beside it")),
        column("kind_data", gettext("What its kind keeps"))
      ] ++ OwnFields.columns(:product, site_id)
  end

  defp in_others(nil), do: []

  defp in_others(site_id) do
    for language <- others(site_id),
        {name, label} <- text_columns() ++ [{"state", gettext("State")}] do
      column("#{name}:#{language}", "#{label} (#{language})")
    end
  end

  defp text_columns do
    [
      {"name", gettext("Name")},
      {"tagline", gettext("Tagline")},
      {"description", gettext("Description")},
      {"address", gettext("Address")},
      {"seo_title", gettext("Title for search engines")},
      {"seo_description", gettext("Text for search engines")}
    ]
  end

  defp others(site_id), do: site_id |> Languages.site() |> tl()

  defp of_variant(site_id) do
    options =
      for place <- @options,
          {name, label} <- [
            {"option", gettext("Option {$place}", place: place)},
            {"value", gettext("Value {$place}", place: place)},
            {"look", gettext("Look {$place}", place: place)}
          ],
          do: column("#{name}_#{place}", label)

    [column("sku", gettext("SKU"))] ++
      options ++
      [
        column("price", gettext("Price"), :number),
        column("price_before", gettext("Price before"), :number),
        column("cost", gettext("Cost"), :number),
        column("currency", gettext("Currency")),
        column("on_shelf", gettext("On the shelf"), :read_only),
        column("to_sell", gettext("To sell"), :read_only),
        column("low_from", gettext("Low from"), :number),
        column("for_sale", gettext("For sale"), :yes_no),
        column("barcode", gettext("Barcode")),
        column("weight_grams", gettext("Weight in grams"), :number),
        column("variant_picture", gettext("Picture of the variant")),
        column("variant_kind_data", gettext("What its kind keeps of the variant"))
      ] ++ OwnFields.columns(:variant, site_id)
  end

  ## Out

  @impl true
  def query(%{opts: opts}) do
    Product |> Ash.Query.for_read(:read, %{}, opts) |> Ash.Query.load(@load)
  end

  @impl true
  def rows(products, %{site_id: site_id} = scope) do
    currency = currency(scope)
    variants = Enum.flat_map(products, & &1.variants)
    of_variants = variants |> OwnFields.cells(:variant, scope) |> own(variants)
    of_products = products |> OwnFields.cells(:product, scope) |> own(products)

    for product <- products do
      photos = Map.new(product.photos, &{&1.variant_id, picture(&1, site_id)})
      facts = Map.merge(facts(product, scope), of_products[product.id])

      product.variants
      |> Enum.map(fn variant ->
        variant
        |> variant_cells(product, photos, currency, scope)
        |> Map.merge(of_variants[variant.id])
      end)
      |> case do
        [] -> [facts]
        [first | others] -> [Map.merge(first, facts) | Enum.map(others, &whose(&1, facts))]
      end
    end
  end

  defp own(cells, records),
    do: records |> Enum.zip(cells) |> Map.new(fn {%{id: id}, cells} -> {id, cells} end)

  defp whose(cells, facts), do: Map.merge(cells, Map.take(facts, ["id", "name"]))

  defp facts(product, %{site_id: site_id}) do
    [main | others] = Languages.site(site_id)
    texts = Map.new(product.texts, &{to_string(&1.language), &1})

    %{
      "id" => product.id,
      "status" => plain(product.status),
      "type" => product.type,
      "collections" => joined(for %{kind: :hand, name: name} <- product.collections, do: name),
      "tags" => joined(product.tags),
      "pictures" => joined(for photo <- product.photos, do: picture(photo, site_id)),
      "picture_texts" => picture_texts(product.photos),
      "option_words" => json(option_words(product.options)),
      "kind" => product.kind,
      "icon" => product.icon,
      "color" => product.color,
      "tax_kind" => product.tax_kind,
      "customs_code" => product.customs_code,
      "count_stock" => yes_no(product.count_stock),
      "sold_out_way" => plain(product.sold_out_way),
      "pre_order_ship_by" => plain(product.pre_order_ship_by),
      "pre_order_cap" => product.pre_order_cap,
      "parts" =>
        joined(for part <- product.parts, do: "#{part.part_variant.sku} x #{part.quantity}"),
      "set_price_way" => if(product.parts != [], do: plain(product.set_price_way)),
      "set_percent_off" => if(product.parts != [], do: product.set_percent_off),
      "related_way" => plain(product.related_way),
      "related" => joined(related(product.related)),
      "kind_data" => json(product.kind_data)
    }
    |> Map.merge(text_cells(texts[main], ""))
    |> Map.merge(in_languages(texts, others))
  end

  defp in_languages(texts, others) do
    for language <- others, text = texts[language], reduce: %{} do
      cells ->
        cells
        |> Map.merge(text_cells(text, ":" <> language))
        |> Map.put("state:" <> language, plain(text.state))
    end
  end

  defp text_cells(nil, _end), do: %{}

  defp text_cells(text, ending) do
    Map.new([:name | @texts], fn name -> {text_column(name) <> ending, Map.fetch!(text, name)} end)
  end

  defp text_column(:slug), do: "address"
  defp text_column(name), do: to_string(name)

  defp picture(%{picture: %{relative_path: path}}, site_id), do: Pictures.address(path, site_id)
  defp picture(_gone, _site_id), do: nil

  defp picture_texts(photos) do
    if Enum.any?(photos, & &1.alt),
      do: Enum.map_join(photos, " | ", &String.replace(&1.alt || "", "|", "/"))
  end

  defp option_words(options) do
    for %{name: name, texts: [_ | _] = texts} <- options, into: %{} do
      words =
        Map.new(
          texts,
          &{to_string(at(&1, :language)), %{"name" => at(&1, :name), "values" => at(&1, :values)}}
        )

      {name, words}
    end
  end

  defp at(map, key), do: Map.get(map, key) || Map.get(map, to_string(key))

  defp related(related) do
    for %{related_product: %{variants: [%{sku: sku} | _more]}} <- related, sku, do: sku
  end

  defp variant_cells(variant, product, photos, currency, scope) do
    listed = variant.listed

    %{
      "sku" => variant.sku,
      "price" => money(variant.price),
      "price_before" => money(variant.compare_at),
      "cost" => money(variant.cost),
      "currency" => currency,
      "on_shelf" => if(listed.counted? and not listed.set?, do: listed.on_shelf),
      "to_sell" => if(listed.counted?, do: listed.to_sell),
      "low_from" => variant.low_from,
      "for_sale" => yes_no(variant.active),
      "barcode" => variant.barcode,
      "weight_grams" => variant.weight_grams,
      "variant_picture" => photos[variant.id],
      "variant_kind_data" => json(variant.kind_data)
    }
    |> Map.merge(option_cells(variant.option_values, product.options, scope))
  end

  defp option_cells(values, options, scope) do
    for {%{name: name, looks: looks}, place} <- Enum.with_index(options, 1), reduce: %{} do
      cells ->
        value = values[name]

        Map.merge(cells, %{
          "option_#{place}" => name,
          "value_#{place}" => value,
          "look_#{place}" => look((looks || %{})[value], scope)
        })
    end
  end

  defp look(%{"media_id" => "" <> id}, %{site_id: site_id} = scope) do
    paths = Mapping.once(scope, {:path, id}, fn -> Looks.paths([id], site_id) end)
    Pictures.address(paths[id], site_id)
  end

  defp look(%{"color" => color}, _scope), do: color
  defp look(_untouched, _scope), do: nil

  defp currency(%{site_id: site_id} = scope),
    do: Mapping.once(scope, :currency, fn -> Stores.currencies([site_id])[site_id] end)

  ## In

  @impl true
  def names(%{"sku" => sku}) when sku != "", do: [{:sku, String.trim(sku)}]
  def names(_no_sku), do: []

  @impl true
  def key(cells, _scope) do
    Enum.find_value(["id", "address", "name"], fn name ->
      case String.trim(cells[name] || "") do
        "" -> nil
        text -> {name, String.downcase(text)}
      end
    end)
  end

  @impl true
  def find(rows, %{run: %{find_by: by}} = scope) do
    ways = Enum.uniq([by, "id", "sku", "address"])
    {:ok, Enum.find_value(ways, &by(&1, rows, scope))}
  end

  defp by("id", rows, scope) do
    case rows |> values("id") |> Enum.map(&Ecto.UUID.cast/1) |> List.first() do
      {:ok, id} -> one(Ash.Query.filter(Product, id == ^id), scope)
      _none -> nil
    end
  end

  defp by("sku", rows, %{opts: opts} = scope) do
    skus = values(rows, "sku")

    if skus != [] do
      Variant
      |> Ash.Query.for_read(:read, %{}, opts)
      |> Ash.Query.filter(sku in ^skus)
      |> Ash.Query.select([:id, :product_id])
      |> Ash.Query.limit(1)
      |> Ash.read_one!()
      |> case do
        nil -> nil
        %{product_id: id} -> one(Ash.Query.filter(Product, id == ^id), scope)
      end
    end
  end

  defp by("address", rows, %{opts: opts, site_id: site_id} = scope) do
    with [slug | _more] <- values(rows, "address"),
         main = site_id |> Languages.site() |> hd(),
         %{product_id: id} <-
           ProductText
           |> Ash.Query.for_read(:read, %{}, opts)
           |> Ash.Query.filter(slug == ^slug and language == ^main)
           |> Ash.Query.limit(1)
           |> Ash.read_one!() do
      one(Ash.Query.filter(Product, id == ^id), scope)
    else
      _none -> nil
    end
  end

  defp by(_another, _rows, _scope), do: nil

  defp one(query, %{opts: opts}),
    do: query |> Ash.Query.for_read(:read, %{}, opts) |> Ash.Query.load(@load) |> Ash.read_one!()

  defp values(rows, column) do
    for %{cells: %{^column => cell}} <- rows,
        text = String.trim(cell),
        text != "",
        uniq: true,
        do: text
  end

  @impl true
  def addresses(rows, scope) do
    Enum.flat_map(rows, fn %{cells: cells} ->
      looks = for place <- @options, look = filled(cells["look_#{place}"]), do: look
      own = for record <- [:product, :variant], do: OwnFields.addresses(cells, record, scope)

      Enum.concat([
        Cells.listed(cells["pictures"] || ""),
        List.wrap(filled(cells["variant_picture"])),
        Enum.reject(looks, &String.starts_with?(&1, "#")),
        Enum.concat(own)
      ])
    end)
  end

  @impl true
  def write([%{line: line} | _more] = rows, product, %{site_id: site_id} = scope) do
    shown = if product, do: [product] |> rows(scope) |> hd(), else: []
    facts = facts_of(rows, Enum.map(of_product(site_id), & &1.name))
    said = Same.changed(facts, List.first(shown) || %{}, of_product(site_id)) |> Map.delete("id")
    paired = pair(rows, product, shown, of_variant(site_id))

    if product != nil and said == %{} and
         Enum.all?(paired, fn {_row, held, said} -> held && said == %{} end) do
      {:ok, :same}
    else
      held = %{product: product, facts: facts, line: line, rows: rows, paired: paired}

      with {:ok, params, later?} <- params(said, held, scope),
           {:ok, written} <- save(params, said, held, scope) do
        {:ok, became(written, later?, scope)}
      end
    end
  end

  defp became(:later, _later?, _scope), do: :later
  defp became(_product, true, %{last?: false}), do: {:later, :done}
  defp became(_product, _later?, _scope), do: :done

  defp facts_of(rows, names) do
    for name <- names, Enum.any?(rows, &is_map_key(&1.cells, name)), into: %{} do
      filled = Enum.find_value(rows, "", fn %{cells: cells} -> filled(cells[name]) end)
      {name, filled}
    end
  end

  defp filled(cell), do: if(String.trim(cell || "") != "", do: cell)

  defp pair(rows, nil, _shown, columns),
    do: Enum.map(rows, &{&1, nil, Same.changed(&1.cells, %{}, columns)})

  defp pair(rows, %{variants: variants}, shown, columns) do
    held = Enum.zip(variants, shown)

    Enum.map(rows, fn row ->
      case Enum.find(held, &theirs?(&1, row, length(variants))) do
        nil -> {row, nil, Same.changed(row.cells, %{}, columns)}
        {variant, cells} -> {row, variant, Same.changed(row.cells, cells, columns)}
      end
    end)
  end

  defp theirs?({variant, _shown}, %{cells: cells}, count) do
    sku = String.trim(cells["sku"] || "")

    case options(cells) do
      [] ->
        count == 1 or (sku != "" and sku == variant.sku)

      options ->
        alike(options) == alike(variant.option_values) or (sku != "" and sku == variant.sku)
    end
  end

  defp alike(values), do: Map.new(values, fn {name, value} -> {tidy(name), tidy(value)} end)
  defp tidy(text), do: text |> to_string() |> String.trim() |> String.downcase()

  defp options(cells) do
    for place <- @options,
        name = filled(cells["option_#{place}"]),
        value = filled(cells["value_#{place}"]),
        do: {String.trim(name), String.trim(value)}
  end

  defp params(said, %{line: line} = held, scope) do
    with {:ok, attrs} <- Cells.read(said, line, fact_kinds()),
         {:ok, custom} <- OwnFields.read(said, line, :product, scope),
         {:ok, variants} <- variants(held, scope),
         {:ok, options} <- option_rows(said, held, scope),
         {:ok, photos} <- photos(said, held, scope),
         {:ok, collections} <- collections(said, scope),
         {:ok, parts, parts_later?} <- parts(said, held, scope),
         {:ok, related, related_later?} <- beside(said, held, scope) do
      content =
        [
          texts: texts(said, held, scope),
          options: options,
          variants: variants,
          photos: photos,
          parts: parts,
          related: related
        ]
        |> Enum.reject(fn {_list, rows} -> is_nil(rows) end)
        |> Map.new()

      params =
        attrs
        |> Map.delete(:status)
        |> without_nothing()
        |> put(:custom, custom, custom != %{})
        |> put(:content, content, content != %{})
        |> put(:collection_ids, collections, not is_nil(collections))

      {:ok, {params, attrs[:status], parts_later?}, related_later?}
    end
  end

  defp fact_kinds do
    [
      {"status", :status, {:one_of, [:draft, :live, :hidden, :archived]}},
      {"type", :type, :text},
      {"tags", :tags, :list},
      {"kind", :kind, :text},
      {"icon", :icon, :text},
      {"color", :color, :text},
      {"tax_kind", :tax_kind, :text},
      {"customs_code", :customs_code, :text},
      {"count_stock", :count_stock, :yes_no},
      {"sold_out_way", :sold_out_way, {:one_of, [:stop, :pre_order, :tell_me]}},
      {"pre_order_ship_by", :pre_order_ship_by, :date},
      {"pre_order_cap", :pre_order_cap, :whole},
      {"set_price_way", :set_price_way, {:one_of, [:own, :parts]}},
      {"set_percent_off", :set_percent_off, :whole},
      {"related_way", :related_way, {:one_of, [:shop, :hand]}},
      {"kind_data", :kind_data, :json}
    ]
  end

  @always [
    :kind,
    :tax_kind,
    :count_stock,
    :sold_out_way,
    :set_price_way,
    :set_percent_off,
    :related_way
  ]

  defp without_nothing(attrs) do
    attrs
    |> Map.reject(fn {name, value} -> is_nil(value) and name in @always end)
    |> then(fn attrs ->
      if attrs[:kind_data] == nil, do: Map.delete(attrs, :kind_data), else: attrs
    end)
  end

  defp put(map, _key, _value, false), do: map
  defp put(map, key, value, true), do: Map.put(map, key, value)

  defp texts(said, %{product: product}, %{site_id: site_id}) do
    [main | others] = Languages.site(site_id)
    held = if product, do: Enum.map(product.texts, &to_string(&1.language)), else: []

    rows = [
      {main, words(said, "")} | Enum.map(others, &{&1, words(said, ":" <> &1)})
    ]

    if product == nil or Enum.any?(rows, fn {_language, words} -> words != %{} end) do
      for {language, words} <- rows,
          language in held or Enum.any?(words, &elem(&1, 1)),
          do: words |> Map.reject(&empty_state?/1) |> Map.put(:language, language)
    end
  end

  defp words(said, ending) do
    for name <- [:name, :state | @texts],
        {:ok, cell} <- [Map.fetch(said, text_column(name) <> ending)],
        into: %{},
        do: {name, text(name, cell)}
  end

  defp empty_state?({name, word}), do: name == :state and word not in [:live, :draft]

  defp text(:state, cell), do: %{"live" => :live, "draft" => :draft}[tidy(cell)]
  defp text(_name, cell), do: if(filled(cell), do: String.trim(cell))

  defp variants(%{product: product, paired: paired}, scope) do
    if product && Enum.all?(paired, fn {_row, held, said} -> held && said == %{} end) do
      {:ok, nil}
    else
      paired
      |> Enum.map(&variant(&1, scope))
      |> together()
      |> case do
        {:ok, rows} -> {:ok, with_others(rows, product)}
        wrong -> wrong
      end
    end
  end

  defp variant({%{line: line, cells: cells}, held, said}, scope) do
    currency = currency(scope)

    with {:ok, attrs} <- Cells.read(said, line, variant_kinds(currency)),
         {:ok, custom} <- OwnFields.read(said, line, :variant, scope) do
      attrs =
        attrs
        |> Map.delete(:currency)
        |> Map.reject(fn {name, value} ->
          is_nil(value) and name in [:sku, :low_from, :active, :kind_data]
        end)
        |> put(:custom, custom, custom != %{})

      {:ok,
       if(held,
         do: Map.put(attrs, :id, held.id),
         else: Map.put(attrs, :option_values, Map.new(options(cells)))
       )}
    end
  end

  defp variant_kinds(currency) do
    [
      {"sku", :sku, :text},
      {"currency", :currency, {:currency, currency}},
      {"price", :price, {:money, currency}},
      {"price_before", :compare_at, {:money, currency}},
      {"cost", :cost, {:money, currency}},
      {"low_from", :low_from, :whole},
      {"for_sale", :active, :yes_no},
      {"barcode", :barcode, :text},
      {"weight_grams", :weight_grams, :whole},
      {"variant_kind_data", :kind_data, :json}
    ]
  end

  defp with_others(rows, nil), do: rows

  defp with_others(rows, %{variants: variants}) do
    said = Map.new(for %{id: id} = row <- rows, do: {id, row})
    new = Enum.reject(rows, &is_map_key(&1, :id))
    Enum.map(variants, &Map.get(said, &1.id, %{id: &1.id})) ++ new
  end

  defp together(answers) do
    case for {:error, problems} <- answers, problem <- problems, do: problem do
      [] -> {:ok, for({:ok, row} <- answers, do: row)}
      problems -> {:error, problems}
    end
  end

  defp option_rows(said, %{product: product, rows: rows, paired: paired, line: line}, scope) do
    held = if product, do: product.options, else: []

    looks? =
      Enum.any?(paired, fn {_row, _held, said} ->
        Enum.any?(@options, &is_map_key(said, "look_#{&1}"))
      end)

    named = named(rows)

    new? =
      Enum.any?(named, fn {name, values} ->
        case Enum.find(held, &(tidy(&1.name) == tidy(name))) do
          nil -> true
          option -> Enum.map(values, &tidy/1) -- Enum.map(option.values, &tidy/1) != []
        end
      end)

    if new? or looks? or is_map_key(said, "option_words") do
      with {:ok, words} <- Cells.read(said, line, [{"option_words", :words, :json}]),
           {:ok, looks} <- looks(rows, scope) do
        {:ok, joined_options(held, named, words, looks)}
      end
    else
      {:ok, nil}
    end
  end

  defp named(rows) do
    rows
    |> Enum.flat_map(&options(&1.cells))
    |> Enum.reduce([], fn {name, value}, named ->
      case List.keyfind(named, tidy(name), 0) do
        nil ->
          named ++ [{tidy(name), {name, [value]}}]

        {key, {name, values}} ->
          List.keyreplace(named, key, 0, {key, {name, with_value(values, value)}})
      end
    end)
    |> Enum.map(&elem(&1, 1))
  end

  defp with_value(values, value) do
    if Enum.any?(values, &(tidy(&1) == tidy(value))), do: values, else: values ++ [value]
  end

  defp joined_options(held, named, words, looks) do
    kept = Enum.map(held, &kept_option(&1, named, looks))

    new =
      for {name, values} <- named,
          not Enum.any?(held, &(tidy(&1.name) == tidy(name))),
          do: %{name: name, values: values, looks: looks[tidy(name)] || %{}}

    Enum.map(kept ++ new, &with_words(&1, words))
  end

  defp kept_option(option, named, looks) do
    {_name, values} =
      Enum.find(named, {nil, []}, fn {name, _values} -> tidy(name) == tidy(option.name) end)

    %{
      id: option.id,
      name: option.name,
      values: Enum.reduce(values, option.values, &with_value(&2, &1)),
      looks: Map.merge(option.looks || %{}, looks[tidy(option.name)] || %{})
    }
  end

  defp with_words(option, %{words: %{} = words}),
    do: Map.put(option, :texts, said_in(words[option.name]))

  defp with_words(option, %{words: nil}), do: Map.put(option, :texts, [])
  defp with_words(option, _not_said), do: option

  defp said_in(%{} = words) do
    for {language, %{} = said} <- words,
        do: %{language: language, name: said["name"], values: said["values"] || %{}}
  end

  defp said_in(_none), do: []

  defp looks(rows, scope) do
    cells =
      for %{line: line, cells: cells} <- rows,
          place <- @options,
          is_map_key(cells, "look_#{place}"),
          name = filled(cells["option_#{place}"]),
          value = filled(cells["value_#{place}"]),
          do:
            {line, "look_#{place}", tidy(name), String.trim(value),
             String.trim(cells["look_#{place}"])}

    cells
    |> Enum.reduce_while({:ok, %{}}, fn {line, column, name, value, cell}, {:ok, looks} ->
      case look_of(cell, scope) do
        {:ok, look} ->
          {:cont, {:ok, Map.update(looks, name, %{value => look}, &Map.put_new(&1, value, look))}}

        {:error, sentence} ->
          {:halt, {:error, [{line, column, sentence}]}}
      end
    end)
  end

  defp look_of("", _scope), do: {:ok, %{}}
  defp look_of("#" <> _rest = color, _scope), do: {:ok, %{"color" => color}}

  defp look_of(address, scope) do
    with {:ok, id} <- Pictures.id(address, scope),
         do: {:ok, if(id, do: %{"media_id" => id}, else: %{})}
  end

  defp photos(
         said,
         %{product: product, facts: facts, paired: paired, line: line},
         %{site_id: site_id} = scope
       ) do
    of_variants? =
      Enum.any?(paired, fn {_row, _held, said} -> is_map_key(said, "variant_picture") end)

    if is_map_key(said, "pictures") or is_map_key(said, "picture_texts") or of_variants? do
      photos = if product, do: product.photos, else: []
      held = Map.new(photos, &{picture(&1, site_id), &1})
      theirs = of_variants(paired)
      listed = listed(facts, photos, site_id)
      alts = alts(facts, product)
      addresses = Enum.uniq(listed ++ Enum.map(theirs, &elem(&1, 0)))

      addresses
      |> Enum.with_index()
      |> Enum.map(&photo(&1, held, alts, theirs, line, scope))
      |> together()
      |> case do
        {:ok, photos} -> {:ok, Enum.reject(photos, &is_nil/1)}
        wrong -> wrong
      end
    else
      {:ok, nil}
    end
  end

  defp of_variants(paired) do
    pictures =
      for {%{cells: cells}, _held, _said} <- paired,
          address = filled(cells["variant_picture"]),
          do: {String.trim(address), Map.new(options(cells))}

    Enum.uniq_by(pictures, &elem(&1, 0))
  end

  defp listed(%{"pictures" => cell}, _photos, _site_id), do: Cells.listed(cell)
  defp listed(_no_column, photos, site_id), do: Enum.map(photos, &picture(&1, site_id))

  defp alts(%{"picture_texts" => cell}, _product),
    do: cell |> String.split("|") |> Enum.map(&String.trim/1)

  defp alts(_no_column, nil), do: []
  defp alts(_no_column, %{photos: photos}), do: Enum.map(photos, &(&1.alt || ""))

  defp photo({address, index}, held, alts, theirs, line, scope) do
    alt = filled(Enum.at(alts, index))
    variant = List.keyfind(theirs, address, 0)

    case held do
      %{^address => %{id: id, variant_id: variant_id}} ->
        {:ok, of_variant(%{id: id, alt: alt}, variant, variant_id)}

      _new ->
        case Pictures.id(address, scope) do
          {:ok, nil} -> {:ok, nil}
          {:ok, id} -> {:ok, of_variant(%{media_id: id, alt: alt}, variant, nil)}
          {:error, sentence} -> {:error, [{line, "pictures", sentence}]}
        end
    end
  end

  defp of_variant(photo, {_address, values}, _before), do: Map.put(photo, :variant, values)
  defp of_variant(photo, nil, nil), do: photo
  defp of_variant(photo, nil, variant_id), do: Map.put(photo, :variant_id, variant_id)

  defp collections(said, scope) do
    case said do
      %{"collections" => cell} ->
        ids = cell |> Cells.listed() |> Enum.map(&collection(&1, scope)) |> Enum.uniq()
        {:ok, ids}

      _not_said ->
        {:ok, nil}
    end
  end

  defp collection(name, %{opts: opts}) do
    find_collection(name, opts) ||
      MishkaCommerce.create_collection!(%{name: name, kind: :hand}, opts).id
  end

  defp find_collection(name, opts) do
    Collection
    |> Ash.Query.for_read(:list, %{}, opts)
    |> Ash.Query.filter(
      kind == :hand and (string_downcase(name) == ^String.downcase(name) or slug == ^name)
    )
    |> Ash.Query.select([:id])
    |> Ash.Query.sort(inserted_at: :asc)
    |> Ash.Query.limit(1)
    |> Ash.read_one!()
    |> then(&(&1 && &1.id))
  end

  defp parts(%{"parts" => cell}, %{line: line}, scope) do
    asked = for part <- Cells.listed(cell), do: part_of(part)
    skus = Enum.map(asked, &elem(&1, 0))
    ids = by_sku(skus, scope)

    case Enum.reject(skus, &is_map_key(ids, &1)) do
      [] ->
        {:ok, for({sku, units} <- asked, do: %{part_variant_id: ids[sku].id, quantity: units}),
         false}

      [missing | _more] ->
        if Mapping.in_file?(scope, {:sku, missing}) and (scope.try? or not scope.last?),
          do: {:ok, nil, :later},
          else: {:error, [{line, "parts", no_such(missing)}]}
    end
  end

  defp parts(_not_said, _held, _scope), do: {:ok, nil, false}

  defp part_of(text) do
    case Regex.run(~r/\A(.+?)\s+[x×*]\s*(\d{1,2})\z/iu, text) do
      [_all, sku, units] -> {String.trim(sku), String.to_integer(units)}
      nil -> {text, 1}
    end
  end

  defp beside(%{"related" => cell}, %{line: line}, scope) do
    skus = Cells.listed(cell)
    found = by_sku(skus, scope)

    case Enum.reject(skus, &is_map_key(found, &1)) do
      [] ->
        ids = skus |> Enum.map(&found[&1].product_id) |> Enum.uniq()
        {:ok, Enum.map(ids, &%{related_product_id: &1}), false}

      [missing | _more] ->
        if Mapping.in_file?(scope, {:sku, missing}) and (scope.try? or not scope.last?),
          do: {:ok, nil, true},
          else: {:error, [{line, "related", no_such(missing)}]}
    end
  end

  defp beside(_not_said, _held, _scope), do: {:ok, nil, false}

  defp by_sku([], _scope), do: %{}

  defp by_sku(skus, %{opts: opts}) do
    Variant
    |> Ash.Query.for_read(:read, %{}, opts)
    |> Ash.Query.filter(sku in ^skus)
    |> Ash.Query.select([:id, :sku, :product_id])
    |> Ash.read!()
    |> Map.new(&{&1.sku, &1})
  end

  defp no_such(sku),
    do: gettext("No product has the SKU “{$sku}”, here or in the file.", sku: sku)

  defp save({_params, _status, :later}, _said, _held, %{last?: false}), do: {:ok, :later}

  defp save({params, status, _later}, _said, %{product: nil} = held, %{opts: opts} = scope) do
    %{run: run} = scope
    keep_lines(params, held, scope)
    status = if run.as_drafts, do: :draft, else: status || :draft
    params = put(params, :goes_to, status, status not in [:draft, :live])

    with {:ok, product} <- MishkaCommerce.create_product(params, opts),
         {:ok, product} <- live(product, status, opts) do
      {:ok, product}
    else
      {:error, error} -> Wrong.of(error, held.rows, Mapping.lines(scope))
    end
  end

  defp save({params, status, _later}, _said, %{product: product} = held, %{opts: opts} = scope) do
    keep_lines(params, held, scope)
    params = put(params, :goes_to, status, status not in [nil, :live])

    with {:ok, product} <- updated(product, params, opts),
         {:ok, product} <- live(product, status, opts) do
      {:ok, product}
    else
      {:error, error} -> Wrong.of(error, held.rows, Mapping.lines(scope))
    end
  end

  defp updated(product, params, _opts) when params == %{}, do: {:ok, product}
  defp updated(product, params, opts), do: MishkaCommerce.update_product(product, params, opts)

  defp live(%{status: :archived} = product, :live, opts) do
    with {:ok, product} <- MishkaCommerce.restore_product(product, %{}, opts),
         do: live(product, :live, opts)
  end

  defp live(product, :live, opts), do: MishkaCommerce.publish_product(product, %{}, opts)
  defp live(product, _another, _opts), do: {:ok, product}

  defp keep_lines(params, %{rows: rows, paired: paired}, scope) do
    lines = Map.new(for {%{line: line}, %{id: id}, _said} <- paired, do: {id, line})
    new = for {%{line: line}, nil, _said} <- paired, do: line

    of_new =
      for {row, line} <-
            Enum.zip(Enum.reject(params[:content][:variants] || [], &is_map_key(&1, :id)), new),
          into: %{},
          do: {row, line}

    first = hd(rows).line

    order =
      for row <- params[:content][:variants] || [], do: lines[row[:id]] || of_new[row] || first

    Mapping.keep_lines(scope, order)
  end
end
