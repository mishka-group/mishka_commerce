# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront do
  @moduledoc """
  What a block of the shop asks. A block draws and nothing else: which products, at what price, with which words, is answered
  here, under the visitor's own policies, so a block a seller edited can show less than this and never more (ADR 0039).

  Each function takes the id of the site the block is on and the block's assigns, of which it reads `language`, `params`,
  `current_user` and `page_source`: what every block of Commerce declares and every page of the shop hands over. A block on any
  other page, with none of them, answers for a guest in the main language of the shop.

      def shop(assigns), do: MishkaCommerce.Storefront.listing(site_id(), assigns)

  A page of the shop reads its product once (`MishkaCommerce.Storefront.Source`), and a block handed it takes it from there.

  ## A store that is paused or closed

  Its products are shown, `open?/1` is false and no card and no page of a product says it can be bought.
  """

  alias MishkaCommerce.Catalogue.{Collections, Product}
  alias MishkaCommerce.Mail.LinkSource
  alias MishkaCommerce.Settings

  alias MishkaCommerce.Storefront.{
    Address,
    Filters,
    Groups,
    Item,
    Items,
    Listing,
    Policies,
    Source,
    Visitor,
    Words
  }

  @doc "Who looks at the page, or nil on a site that is no store."
  @spec visitor(String.t(), map()) :: Visitor.t() | nil
  def visitor(site_id, assigns) do
    asked = params(assigns)["currency"]

    case Source.visitor(assigns[:page_source], site_id, assigns) do
      %Visitor{} = visitor ->
        visitor

      nil ->
        Visitor.of(site_id, assigns[:language], currency: asked, actor: assigns[:current_user])
    end
  end

  defp params(assigns), do: if(is_map(assigns[:params]), do: assigns[:params], else: %{})

  @doc """
  A list of products as the address asked for it, in a list of one, or in an empty one on a site that is no store, so a template
  writes `:for={list <- products(assigns)}`. `opts` are those of `MishkaCommerce.Storefront.Listing.read/3`; with
  `collection: ""` it is the collection of the page, and the whole shop on a page of none.
  """
  @spec listing(String.t(), map(), keyword()) :: [Listing.t()]
  def listing(site_id, assigns, opts \\ []) do
    for %Visitor{} = visitor <- [visitor(site_id, assigns)],
        do:
          visitor
          |> Listing.read(params(assigns), within(opts, assigns, visitor))
          |> only_shown(visitor)
  end

  defp within(opts, assigns, visitor) do
    case opts[:collection] do
      "" -> Keyword.put(opts, :collection, of_the_page(assigns, visitor))
      _named_or_none -> opts
    end
  end

  defp of_the_page(assigns, visitor) do
    with %{slug: slug} <- Source.collection(assigns[:page_source], visitor), do: slug
  end

  @doc """
  A few products for a block on any page, whatever the address asks: `:newest`, `:on_sale`, or `{:collection, slug}` for the
  first of a collection in its own order.
  """
  @spec few(String.t(), map(), :newest | :on_sale | {:collection, String.t()}, pos_integer()) ::
          [Item.t()]
  def few(site_id, assigns, which, how_many) do
    opts = [count: false, per_page: how_many |> max(1) |> min(48)] ++ of(which)

    Enum.flat_map(
      listing(site_id, Map.put(assigns, :params, currency(assigns)), opts),
      & &1.items
    )
  end

  defp of(:newest), do: []
  defp of(:on_sale), do: [on_sale: true]
  defp of({:collection, slug}), do: [collection: slug]

  defp currency(assigns), do: Map.take(params(assigns), ["currency"])

  @doc "The product of the page, or the one at `slug`: in a list of one, or in an empty one when there is none to show."
  @spec product(String.t(), map(), String.t() | nil) :: [Item.t()]
  def product(site_id, assigns, slug \\ nil) do
    params = params(assigns)
    slug = if slug in [nil, ""], do: params["slug"], else: slug

    with %Visitor{} = visitor <- visitor(site_id, assigns),
         {:ok, item} <- item(assigns[:page_source], visitor, slug, params["variant"]) do
      only_shown([item], visitor)
    else
      _nothing_to_show -> []
    end
  end

  defp item(source, visitor, slug, variant) do
    with :error <- Source.item(source, visitor, slug, variant),
         {:ok, item, _product} <- Items.page(visitor, slug, variant),
         do: {:ok, item}
  end

  @doc """
  The collection of the page, or the one at `slug`, as `MishkaCommerce.Storefront.Groups.at/2` has it: in a list of one, or in an
  empty one when there is none to show.
  """
  @spec collection(String.t(), map(), String.t() | nil) :: [Groups.t()]
  def collection(site_id, assigns, slug \\ nil) do
    case visitor(site_id, assigns) do
      nil -> []
      visitor -> List.wrap(collection_at(slug, assigns, visitor))
    end
  end

  defp collection_at(slug, assigns, visitor) when slug in [nil, ""] do
    Source.collection(assigns[:page_source], visitor) ||
      Groups.at(visitor, params(assigns)["slug"])
  end

  defp collection_at(slug, _assigns, visitor), do: Groups.at(visitor, slug)

  @doc "Up to `how_many` collections of the `:menu`, of the `:home` page, or `:all`, with a picture each."
  @spec collections(String.t(), map(), :menu | :home | :all, pos_integer()) :: [Groups.t()]
  def collections(site_id, assigns, which, how_many) do
    case visitor(site_id, assigns) do
      nil ->
        []

      visitor ->
        visitor
        |> groups(assigns, which, how_many |> max(1) |> min(24))
        |> Groups.pictured(visitor)
    end
  end

  defp groups(visitor, assigns, which, how_many) do
    case which == :menu && Source.menu(assigns[:page_source], visitor) do
      menu when is_list(menu) -> Enum.take(menu, how_many)
      _not_read -> Groups.few(visitor, which, how_many)
    end
  end

  @doc """
  The products beside this one: as the seller chose, or what is bought together with it and then what shares a collection
  with it.
  """
  @spec related(String.t(), map(), Item.t(), pos_integer()) :: [Item.t()]
  def related(site_id, assigns, %{id: id}, how_many) do
    with %Visitor{} = visitor <- visitor(site_id, assigns),
         [_ | _] = ids <- related_ids(id, assigns[:page_source], visitor, how_many) do
      Product
      |> Ash.Query.for_read(
        :public_shelf,
        %{language: visitor.language, among: ids, order: :best_match},
        Visitor.scope(visitor)
      )
      |> Ash.Query.select(Items.selects())
      |> Ash.Query.load(Items.loads(visitor))
      |> Ash.read!()
      |> Items.cards(visitor)
      |> only_shown(visitor)
    else
      _none -> []
    end
  end

  defp related_ids(id, source, visitor, how_many) do
    case with_related(Source.product(source, visitor, id) || id, Visitor.scope(visitor)) do
      {:ok, %{public_related: rows, related_way: way} = product} ->
        chosen = for %{source: ^way, related_product_id: id} <- rows, do: id
        chosen |> Enum.take(how_many) |> then(&filled(&1, way, product, how_many))

      _not_there ->
        []
    end
  end

  defp with_related(%Product{} = product, scope), do: Ash.load(product, :public_related, scope)

  defp with_related(id, scope),
    do: MishkaCommerce.public_product(id, [load: [:public_related]] ++ scope)

  defp filled(chosen, way, product, how_many)
       when way != :hand and length(chosen) < how_many do
    (chosen ++ Collections.beside_ids(product, how_many)) |> Enum.uniq() |> Enum.take(how_many)
  end

  defp filled(chosen, _way, _product, _how_many), do: chosen

  @doc "The options that narrow a list, each `%{name:, label:, values: [%{value:, label:}]}`, the label to
  read and the name and the value for the address, and whether the price and the stock do."
  @spec filters(String.t(), map()) :: %{
          price?: boolean(),
          stock?: boolean(),
          options: [
            %{
              name: String.t(),
              label: String.t(),
              values: [%{value: String.t(), label: String.t()}]
            }
          ]
        }
  def filters(site_id, assigns) do
    case visitor(site_id, assigns) do
      nil ->
        %{price?: false, stock?: false, options: []}

      visitor ->
        offered = Filters.offered(site_id)

        %{
          price?: "price" in offered,
          stock?: "in_stock" in offered,
          options: Filters.of(visitor)
        }
    end
  end

  @doc "What the address asks of a list: the words, the order and the filters that are on."
  @spec asked(String.t(), map()) :: struct()
  def asked(site_id, assigns) do
    case visitor(site_id, assigns) do
      nil -> struct!(Listing.Asked, [])
      visitor -> Listing.asked(visitor, params(assigns), of_the_page(assigns, visitor))
    end
  end

  @doc "How many products a guest finds in the store."
  @spec on_sale(String.t()) :: non_neg_integer()
  def on_sale(site_id),
    do: Product |> Ash.Query.for_read(:public_read, %{}, tenant: site_id) |> Ash.count!()

  @doc "How the store draws its products: the look of a card and the shape of a photo."
  @spec look(String.t()) :: %{card: String.t(), photo: String.t()}
  def look(site_id) do
    %{
      card: Settings.get("commerce.storefront.card", site_id),
      photo: Settings.get("commerce.storefront.photo", site_id)
    }
  end

  @doc "Where the shop is, or a page of it by its kind; nil while it is not shown."
  @spec address(String.t(), map(), String.t()) :: String.t() | nil
  def address(site_id, assigns, kind \\ "commerce:shop") do
    with %Visitor{} = visitor <- visitor(site_id, assigns), do: Address.page(visitor, kind)
  end

  @doc """
  The address of the page itself with `changes` made to what it asks: `nil` takes a parameter out. A change of anything but
  the page starts at the first one.
  """
  @spec here(map(), map()) :: String.t()
  def here(assigns, changes) do
    asked =
      assigns
      |> params()
      |> Map.take(["currency", "page" | Listing.parameters()])
      |> Map.drop(if(is_map_key(changes, "page"), do: [], else: ["page"]))
      |> Map.merge(changes)
      |> Map.reject(fn {_name, value} -> value in [nil, "", %{}] end)

    if asked == %{}, do: "?", else: "?" <> Plug.Conn.Query.encode(asked)
  end

  @doc "The currencies a visitor may read prices in, `%{code:, href:, chosen?:}` each; none when there is one alone."
  @spec currencies(String.t(), map()) :: [map()]
  def currencies(site_id, assigns) do
    with %Visitor{charged: charged} = visitor <- visitor(site_id, assigns),
         [_one, _another | _] = codes <- Visitor.currencies(visitor) do
      for code <- codes do
        changes = %{
          "currency" => if(code != charged, do: code),
          "variant" => params(assigns)["variant"]
        }

        %{code: code, href: here(assigns, changes), chosen?: code == visitor.currency}
      end
    else
      _one_alone -> []
    end
  end

  @doc "The pages of rules that are live, `%{title:, href:}` each, for `footer`, `checkout` or `emails`."
  @spec policies(String.t(), map(), String.t()) :: [map()]
  def policies(site_id, assigns, place \\ "footer") do
    case visitor(site_id, assigns) do
      nil -> []
      visitor -> Policies.links(visitor, place)
    end
  end

  @doc """
  What is behind the link of an email the page was opened by, for the blocks of one of `kinds`: in a list of one, or in an empty one on
  any other page. The page after an order has that order. In the preview of such a page, in `state`, it is an example (`MishkaCommerce.Mail.LinkSource.sample/3`).
  """
  @spec behind_link(String.t(), map(), String.t() | nil, [atom()]) :: [LinkSource.t()]
  def behind_link(site_id, assigns, state, kinds) do
    case assigns[:page_source] || example(site_id, assigns, state) do
      %LinkSource{kind: kind} = source -> if kind in kinds, do: [source], else: []
      %Source{thanks: %{order: %LinkSource{} = order}} -> [order]
      _another_page -> []
    end
  end

  defp example(_site_id, _assigns, nil), do: nil

  defp example(site_id, assigns, state) do
    with %Visitor{language: language} <- visitor(site_id, assigns),
         do: LinkSource.sample(state, language, site_id)
  end

  @doc "Whether the store sells now. A paused one shows its products and sells none."
  @spec open?(String.t()) :: boolean()
  def open?(site_id) do
    case MishkaCommerce.public_store_profile(tenant: site_id) do
      {:ok, profile} -> Visitor.open?(profile)
      _no_store -> false
    end
  end

  @doc "Why nothing can be bought now, in the words of the shop, or nil."
  @spec paused(String.t()) :: String.t() | nil
  def paused(site_id) do
    if open?(site_id),
      do: nil,
      else:
        Words.said("The shop is taking a break. You can look around, and buy when it is back.")
  end

  defp only_shown(%Listing{items: items} = listing, visitor),
    do: %{listing | items: only_shown(items, visitor)}

  defp only_shown(items, %{open?: true}), do: items

  defp only_shown(items, _paused),
    do: Enum.map(items, &%{&1 | buy: %{&1.buy | way: :none}})
end
