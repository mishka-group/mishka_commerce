# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Maps.Collections do
  @moduledoc """
  The collections, one a row: those kept by hand with their products, by a SKU of each and in their order, and those that fill
  themselves with their rules. One is found by its id, else by its address.

  Products are only added, and those of the cell stand first, in its order. One that is not in the cell stays, as a row that is not in
  the file does.
  """

  @behaviour MishkaCommerce.Io.Mapping

  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCommerce.Io.Cells, only: [joined: 1, json: 1, plain: 1, yes_no: 1]
  import MishkaCommerce.Io.Mapping, only: [column: 2, column: 3]

  require Ash.Query

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{Collection, CollectionItem, Variant}
  alias MishkaCommerce.Io.{Cells, OwnFields, Same, Wrong}

  @at_once 100

  @impl true
  def key, do: "collections"

  @impl true
  def label, do: gettext("Collections")

  @impl true
  def permissions, do: ["admin:dashboard:commerce:catalogue", "admin:api:commerce:catalogue"]

  @impl true
  def find_by, do: [{gettext("Address"), "address"}]

  @impl true
  def columns(site_id) do
    [
      column("id", gettext("Id")),
      column("name", gettext("Name")),
      column("address", gettext("Address")),
      column("note", gettext("Note")),
      column("kind", gettext("Filled")),
      column("match", gettext("Rules that must hold")),
      column("rules", gettext("Rules")),
      column("sort", gettext("Order")),
      column("in_menu", gettext("In the menu"), :yes_no),
      column("on_home", gettext("On the home page"), :yes_no),
      column("hidden", gettext("Hidden"), :yes_no),
      column("products", gettext("Products"))
    ] ++ in_others(site_id) ++ OwnFields.columns(:collection, site_id)
  end

  defp in_others(nil), do: []

  defp in_others(site_id) do
    for language <- others(site_id),
        {name, label} <- [{"name", gettext("Name")}, {"note", gettext("Note")}],
        do: column("#{name}:#{language}", "#{label} (#{language})")
  end

  defp others(site_id), do: site_id |> Languages.site() |> tl()

  @impl true
  def query(%{opts: opts}), do: Ash.Query.for_read(Collection, :list, %{}, opts)

  @impl true
  def rows(collections, scope) do
    own = OwnFields.cells(collections, :collection, scope)
    products = products(for(%{kind: :hand, id: id} <- collections, do: id), scope)

    Enum.zip_with(collections, own, fn %{id: id} = collection, own ->
      [collection |> of_collection(products[id]) |> Map.merge(own)]
    end)
  end

  defp of_collection(collection, products) do
    said =
      for text <- collection.texts || [],
          name <- [:name, :note],
          into: %{},
          do: {"#{name}:#{at(text, :language)}", at(text, name)}

    Map.merge(said, %{
      "id" => collection.id,
      "name" => collection.name,
      "address" => collection.slug,
      "note" => collection.note,
      "kind" => plain(collection.kind),
      "match" => plain(collection.match),
      "rules" => json(collection.rules),
      "sort" => plain(collection.sort),
      "in_menu" => yes_no(collection.in_menu),
      "on_home" => yes_no(collection.on_home),
      "hidden" => yes_no(collection.hidden),
      "products" => joined(products || [])
    })
  end

  defp at(map, key), do: Map.get(map, key) || Map.get(map, to_string(key))

  defp products([], _scope), do: %{}

  defp products(ids, %{opts: opts}) do
    CollectionItem
    |> Ash.Query.for_read(:read, %{}, opts)
    |> Ash.Query.filter(collection_id in ^ids)
    |> Ash.Query.sort(position: :asc, id: :asc)
    |> Ash.Query.load(product: [variants: [:sku]])
    |> Ash.read!()
    |> Enum.group_by(& &1.collection_id, &sku/1)
    |> Map.new(fn {id, skus} -> {id, Enum.reject(skus, &is_nil/1)} end)
  end

  defp sku(%{product: %{variants: [%{sku: sku} | _more]}}), do: sku
  defp sku(_no_product), do: nil

  @impl true
  def find([%{cells: cells}], %{run: %{find_by: by}} = scope),
    do: {:ok, Enum.find_value(Enum.uniq([by, "id", "address"]), &by(&1, cells, scope))}

  defp by("id", %{"id" => id}, scope),
    do: if(id = Cells.id(id), do: one(Ash.Query.filter(Collection, id == ^id), scope))

  defp by("address", %{"address" => slug}, scope) do
    case String.trim(slug) do
      "" -> nil
      slug -> one(Ash.Query.filter(Collection, slug == ^slug), scope)
    end
  end

  defp by(_column, _cells, _scope), do: nil

  defp one(query, %{opts: opts}),
    do: query |> Ash.Query.for_read(:list, %{}, opts) |> Ash.Query.limit(1) |> Ash.read_one!()

  @impl true
  def write(
        [%{line: line, cells: cells}] = rows,
        collection,
        %{site_id: site_id, opts: opts} = scope
      ) do
    shown = if collection, do: [collection] |> rows(scope) |> hd() |> hd(), else: %{}
    said = cells |> Same.changed(shown, columns(site_id)) |> Map.delete("id")

    if collection && said == %{} do
      {:ok, :same}
    else
      with {:ok, attrs} <- Cells.read(said, line, kinds()),
           {:ok, custom} <- OwnFields.read(said, line, :collection, scope),
           {:ok, products} <- wanted(said, line, scope),
           attrs = attrs |> with_texts(said, collection, site_id) |> with_custom(custom),
           {:ok, collection} <- save(collection, attrs, rows, opts),
           {:ok, _collection} <- filled(collection, products, rows, opts) do
        {:ok, :done}
      end
    end
  end

  defp kinds do
    [
      {"name", :name, :text},
      {"address", :slug, :text},
      {"note", :note, :text},
      {"kind", :kind, {:one_of, [:hand, :rule]}},
      {"match", :match, {:one_of, [:all, :any]}},
      {"rules", :rules, :json},
      {"sort", :sort, :text},
      {"in_menu", :in_menu, :yes_no},
      {"on_home", :on_home, :yes_no},
      {"hidden", :hidden, :yes_no}
    ]
  end

  defp with_custom(attrs, custom),
    do: if(custom == %{}, do: attrs, else: Map.put(attrs, :custom, custom))

  defp with_texts(attrs, said, collection, site_id) do
    languages = others(site_id)

    if Enum.any?(languages, &(is_map_key(said, "name:#{&1}") or is_map_key(said, "note:#{&1}"))) do
      held = held(collection)
      texts = Enum.map(languages, &words(&1, said, held[&1]))
      Map.put(attrs, :texts, Enum.reject(texts, &(&1.name == "" and &1.note == "")))
    else
      attrs
    end
  end

  defp held(%{texts: [_text | _more] = texts}),
    do: Map.new(texts, &{to_string(at(&1, :language)), &1})

  defp held(_none), do: %{}

  defp words(language, said, held) do
    for name <- [:name, :note], into: %{language: language} do
      word = said["#{name}:#{language}"] || (held && at(held, name)) || ""
      {name, String.trim(word)}
    end
  end

  defp wanted(%{"products" => cell}, line, %{opts: opts}) do
    skus = Cells.listed(cell)

    found =
      Variant
      |> Ash.Query.for_read(:read, %{}, opts)
      |> Ash.Query.filter(sku in ^skus)
      |> Ash.Query.select([:id, :sku, :product_id])
      |> Ash.read!()
      |> Map.new(&{&1.sku, &1.product_id})

    case Enum.reject(skus, &is_map_key(found, &1)) do
      [] ->
        ids = skus |> Enum.map(&found[&1]) |> Enum.uniq()
        {:ok, ids}

      missing ->
        {:error,
         [
           {line, "products",
            gettext("No product has the SKU “{$sku}”. Bring the products in first.",
              sku: hd(missing)
            )}
         ]}
    end
  end

  defp wanted(_not_said, _line, _scope), do: {:ok, []}

  defp save(nil, attrs, rows, opts) do
    attrs
    |> Map.reject(fn {name, value} ->
      is_nil(value) and name in [:kind, :match, :sort, :in_menu, :on_home, :hidden, :rules]
    end)
    |> MishkaCommerce.create_collection(opts)
    |> done(rows)
  end

  defp save(collection, attrs, rows, opts) do
    steps = [
      {&MishkaCommerce.update_collection/3, [:name, :note, :texts, :custom]},
      {&MishkaCommerce.arrange_collection/3, [:sort, :match]},
      {&MishkaCommerce.show_collection/3, [:in_menu, :on_home, :hidden]}
    ]

    Enum.reduce_while(steps, {:ok, collection}, fn {save, names}, {:ok, collection} ->
      attrs
      |> Map.take(names)
      |> then(&if(&1 == %{}, do: {:ok, collection}, else: save.(collection, &1, opts)))
      |> done(rows)
      |> on()
    end)
  end

  defp on({:ok, record}), do: {:cont, {:ok, record}}
  defp on(wrong), do: {:halt, wrong}

  defp filled(collection, [], _rows, _opts), do: {:ok, collection}

  defp filled(%{kind: :rule}, _products, [%{line: line}], _opts),
    do:
      {:error,
       [
         {line, "products",
          gettext("This collection fills itself by its rules, so no product is added to it.")}
       ]}

  defp filled(collection, products, rows, opts) do
    held = held_products(collection, opts)

    added =
      (products -- held)
      |> Enum.chunk_every(@at_once)
      |> Enum.reduce_while({:ok, collection}, fn ids, {:ok, collection} ->
        collection |> MishkaCommerce.add_to_collection(ids, opts) |> done(rows) |> on()
      end)

    with {:ok, collection} <- added, do: in_order(collection, products, rows, opts)
  end

  defp in_order(collection, products, rows, opts) do
    products
    |> Enum.with_index()
    |> Enum.reduce_while({{:ok, collection}, held_products(collection, opts)}, fn
      {id, place}, {{:ok, collection}, held} ->
        if Enum.at(held, place) == id,
          do: {:cont, {{:ok, collection}, held}},
          else: collection |> placed(id, place, rows, opts) |> then(&moved(&1, held, id, place))
    end)
    |> elem(0)
  end

  defp placed(collection, id, place, rows, opts),
    do: collection |> MishkaCommerce.place_in_collection(id, place, opts) |> done(rows)

  defp moved({:ok, collection}, held, id, place) do
    held = held |> List.delete(id) |> List.insert_at(place, id)
    {:cont, {{:ok, collection}, held}}
  end

  defp moved(wrong, held, _id, _place), do: {:halt, {wrong, held}}

  defp held_products(%{id: id}, opts) do
    CollectionItem
    |> Ash.Query.for_read(:read, %{}, opts)
    |> Ash.Query.filter(collection_id == ^id)
    |> Ash.Query.sort(position: :asc, id: :asc)
    |> Ash.read!()
    |> Enum.map(& &1.product_id)
  end

  defp done({:ok, record}, _rows), do: {:ok, record}
  defp done({:error, error}, rows), do: Wrong.of(error, rows)
end
