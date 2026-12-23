# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Feeds do
  @moduledoc """
  What other sites read of a store's products, a file a format (`MishkaCommerce.Plugin.Feed`). Commerce brings one, the plain feed
  (`MishkaCommerce.Storefront.PlainFeed`), and each other format is a plugin's.

  The products are read as a guest, in the main language of the shop, a hundred at a time, and what a plugin keeps back
  (`commerce:product:before_show`) is in no feed. One with no address, while the page of a product
  is missing or not shown, is left out as `"no_page"`. A feed is a file made ahead (`MishkaCommerce.Storefront.ProductFeed`): a request
  for it reads the file and never the products. A product counts once, and is in when one of its variants is.
  Its parts are packed here and nowhere else, a thousand things in each, so unpacking one is bounded.
  """

  require Ash.Query

  alias MishkaCmsCore.Runtime.Seo
  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.{Failure, Plugins, Settings}
  alias MishkaCommerce.Plugin.Feed

  alias MishkaCommerce.Storefront.{
    Address,
    FeedPart,
    Items,
    ProductFeed,
    RichData,
    Shown,
    Thing,
    Visitor
  }

  @at_a_time 100
  @a_part 1_000
  @known [:no_photo, :no_price, :no_barcode, :no_sku]
  @most_examples 6
  @off "commerce.storefront.feeds_off"
  @not_sold [:sold_out, :tell_me]

  @doc "The address of a feed on its site, whole."
  @spec address(String.t(), String.t()) :: String.t() | nil
  def address(site_id, key) do
    Seo.absolute("/commerce/feed/" <> key, Address.base(site_id))
  end

  @doc "Whether the store hands the feed `key` out. One that is off answers as an address nobody has."
  @spec on?(String.t(), String.t()) :: boolean()
  def on?(site_id, key), do: key not in Settings.get(@off, site_id)

  @doc "Hands a feed out or stops it, as `actor`, who keeps the storefront."
  @spec switch(map(), String.t(), String.t(), boolean()) :: {:ok, [String.t()]} | {:error, term()}
  def switch(actor, site_id, key, on?) do
    others = List.delete(Settings.get(@off, site_id), key)
    Settings.put(actor, @off, if(on?, do: others, else: others ++ [key]), site_id)
  end

  @doc "Each feed the store has with what was built of it, `{plugin, row}`; a new one gets its row."
  @spec all(String.t()) :: [{module(), struct()}]
  def all(site_id) do
    opts = [tenant: site_id, authorize?: false]
    rows = ProductFeed |> Ash.read!(opts) |> Map.new(&{&1.key, &1})

    for plugin <- Plugins.all(Feed, site_id), key = plugin.info().key do
      {plugin, rows[key] || Ash.create!(ProductFeed, %{key: key}, [action: :system_open] ++ opts)}
    end
  end

  @doc """
  Asks for every feed of the store again, as its products changed, the first time too. It is built ten minutes after the last at
  the soonest.
  """
  @spec changed(String.t()) :: :ok | {:error, term()}
  def changed(site_id) do
    opts = [tenant: site_id, authorize?: false, return_errors?: true]
    keys = for plugin <- Plugins.all(Feed, site_id), do: %{key: plugin.info().key}

    with :ok <- keys |> Ash.bulk_create(ProductFeed, :system_open, opts) |> done(),
         do: noted(opts)
  end

  defp noted(opts) do
    ProductFeed
    |> Ash.Query.filter(is_nil(changed_at) or changed_at <= built_at)
    |> Ash.bulk_update(:system_changed, %{}, opts)
    |> done()
  end

  defp done(%Ash.BulkResult{status: :success}), do: :ok
  defp done(%Ash.BulkResult{errors: errors}), do: {:error, errors}

  ## Reading one

  @doc "The file of the feed `key`, as a stream of its parts, with how it is served; `:error` when it is off or not built yet."
  @spec file(String.t(), String.t()) ::
          {:ok,
           %{
             content_type: String.t(),
             extension: String.t(),
             built_at: DateTime.t(),
             body: Enumerable.t()
           }}
          | :error
  def file(site_id, key) do
    with {:ok, plugin} <- Plugins.fetch(Feed, key, site_id),
         true <- on?(site_id, key),
         {:ok, %{} = feed} <- MishkaCommerce.public_product_feed(key, tenant: site_id) do
      info = plugin.info()

      {:ok,
       %{
         content_type: info.content_type,
         extension: info.extension,
         built_at: feed.built_at,
         body: Stream.unfold(0, &part(feed, &1))
       }}
    else
      _off_or_not_built -> :error
    end
  end

  # sobelow_skip ["DOS.Decompression"]
  defp part(feed, place) do
    case MishkaCommerce.public_feed_part(feed.id, feed.version, place, tenant: feed.site_id) do
      {:ok, %{body: body}} -> {:zlib.gunzip(body), place + 1}
      _no_more -> nil
    end
  end

  ## Building one

  @doc "Writes the file of a feed, as its row then says it: `{:ok, facts}`, or `:error` when its plugin failed or is off."
  @spec build(struct()) :: {:ok, map()} | :error
  def build(%{key: key, site_id: site_id} = feed) do
    with {:ok, plugin} <- Plugins.fetch(Feed, key, site_id),
         %Visitor{} = visitor <- main(site_id) do
      written(feed, plugin, visitor)
    else
      _off_or_no_store -> :error
    end
  rescue
    error ->
      Failure.log("Building the feed #{key}", :error, error, __STACKTRACE__)
      :error
  end

  defp main(site_id), do: Visitor.of(site_id, nil)

  defp written(feed, plugin, visitor) do
    version = Ash.UUIDv7.generate()
    store = store(visitor)

    start = %{
      count: 0,
      left_out: %{},
      examples: [],
      no_barcode: 0,
      place: 0,
      held: [edge(plugin, :open, store)],
      things: 0
    }

    told =
      visitor
      |> products()
      |> Enum.reduce(start, fn product, told ->
        told |> told_of(product, plugin, visitor) |> full(feed, version)
      end)

    put(%{told | held: [told.held, edge(plugin, :close, store)]}, feed, version)
    facts = Map.take(told, [:count, :left_out, :examples, :no_barcode])
    {:ok, Map.merge(facts, %{version: version, built_at: DateTime.utc_now()})}
  end

  defp store(%{site_id: site_id} = visitor) do
    {:ok, %{name: name}} = SiteState.get(site_id)
    base = Address.base(site_id)

    %{
      name: name,
      language: visitor.language,
      currency: visitor.charged,
      base: base,
      url: Seo.absolute(Address.page(visitor, "commerce:shop") || "/", base)
    }
  end

  defp edge(plugin, callback, store) do
    if function_exported?(plugin, callback, 1), do: apply(plugin, callback, [store]), else: ""
  end

  defp products(visitor) do
    query =
      Product
      |> Ash.Query.for_read(:public_read, %{}, Visitor.scope(visitor))
      |> Ash.Query.unset(:sort)
      |> Ash.Query.sort(:id)
      |> Ash.Query.limit(@at_a_time)
      |> Ash.Query.load(Items.whole(visitor))

    Stream.unfold(nil, fn after_id ->
      page = if after_id, do: Ash.Query.filter(query, id > ^after_id), else: query

      case Ash.read!(page) do
        [] -> nil
        products -> {Shown.keep(products, visitor), List.last(products).id}
      end
    end)
    |> Stream.flat_map(&Items.told(&1, visitor))
  end

  defp told_of(told, {product, notes}, plugin, visitor) do
    answers =
      product
      |> things(notes, visitor)
      |> Enum.map(fn thing -> Failure.guarded(plugin, :entry, [thing]) end)

    entries = for {:ok, {:ok, entry}} <- answers, do: entry
    if Enum.any?(answers, &(not match?({:ok, _answer}, &1))), do: raise("its plugin failed")

    if entries == [],
      do: left_out(told, product, why(answers)),
      else: %{
        told
        | count: told.count + 1,
          no_barcode:
            told.no_barcode + if(Enum.any?(product.public_variants, & &1.barcode), do: 0, else: 1),
          things: told.things + length(entries),
          held: [told.held | entries]
      }
  end

  defp left_out(%{left_out: counted, examples: examples} = told, product, why) do
    [%{name: name} | _others] = product.public_texts

    %{
      told
      | left_out: Map.update(counted, why, 1, &(&1 + 1)),
        examples:
          Enum.take(
            examples ++ [%{"id" => product.id, "name" => name, "why" => why}],
            @most_examples
          )
    }
  end

  defp why([]), do: "no_page"
  defp why([{:ok, {:skip, reason}} | _]) when reason in @known, do: to_string(reason)
  defp why(_other), do: "other"

  defp full(%{things: things} = told, feed, version) when things >= @a_part,
    do: put(told, feed, version)

  defp full(told, _feed, _version), do: told

  defp put(told, %{id: id, site_id: site_id}, version) do
    Ash.create!(
      FeedPart,
      %{feed_id: id, version: version, place: told.place, body: :zlib.gzip(told.held)},
      action: :system_write,
      tenant: site_id,
      authorize?: false
    )

    %{told | place: told.place + 1, held: [], things: 0}
  end

  defp things(product, notes, visitor) do
    [text | _] = product.public_texts

    link =
      Address.plain(visitor.site_id, "commerce:product", visitor.language, %{"slug" => text.slug})

    base = Address.base(visitor.site_id)

    for variant <- product.public_variants, is_binary(link) do
      %{picture: picture, price: price} = Items.sold(product, variant, visitor)

      %Thing{
        id: variant.sku || variant.id,
        product_id: product.id,
        title: text.name,
        text: text.description || text.tagline || "",
        options: variant.option_values,
        link: Seo.absolute(link, base),
        picture: picture && Seo.absolute(picture, base),
        currency: visitor.charged,
        sku: variant.sku,
        barcode: variant.barcode,
        there: there(notes[variant.id]),
        ship_by: product.pre_order_ship_by
      }
      |> priced(price)
      |> grouped(product, variant)
    end
  end

  defp priced(thing, nil), do: thing

  defp priced(thing, %{was: nil, amount: amount}),
    do: %{thing | price: RichData.number(amount)}

  defp priced(thing, %{was: was, amount: amount}),
    do: %{thing | price: RichData.number(was), sale_price: RichData.number(amount)}

  defp grouped(thing, %{public_variants: [_one]}, _variant), do: thing

  defp grouped(%{link: link} = thing, %{id: id}, variant),
    do: %{thing | group: id, link: link <> "?variant=" <> variant.id}

  defp there(note) when note in @not_sold, do: :sold_out
  defp there(:pre_order), do: :pre_order
  defp there(_there), do: :in_stock

  @doc "Takes away every part but those of the version the row names now, or keeps the old ones when it was not written."
  @spec clean({:ok, struct()} | {:error, term()}, struct()) :: :ok
  def clean(result, %{id: id, site_id: site_id, version: before}) do
    now =
      case result do
        {:ok, %{version: version}} -> version
        {:error, _not_written} -> before
      end

    FeedPart
    |> Ash.Query.filter(feed_id == ^id)
    |> but(now)
    |> Ash.bulk_destroy!(:system_drop, %{}, tenant: site_id, authorize?: false)

    :ok
  end

  defp but(parts, nil), do: parts
  defp but(parts, version), do: Ash.Query.filter(parts, version != ^version)
end
