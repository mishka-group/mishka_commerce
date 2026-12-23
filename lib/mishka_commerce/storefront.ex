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

  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.Settings

  alias MishkaCommerce.Storefront.{
    Address,
    Filters,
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
  writes `:for={list <- products(assigns)}`. `opts` are those of `MishkaCommerce.Storefront.Listing.read/3`.
  """
  @spec listing(String.t(), map(), keyword()) :: [Listing.t()]
  def listing(site_id, assigns, opts \\ []) do
    for %Visitor{} = visitor <- [visitor(site_id, assigns)],
        do: visitor |> Listing.read(params(assigns), opts) |> only_shown(visitor)
  end

  @doc "A few products for a block on any page, whatever the address asks: `:newest` or `:on_sale`."
  @spec few(String.t(), map(), :newest | :on_sale, pos_integer()) :: [Item.t()]
  def few(site_id, assigns, which, how_many) do
    opts = [on_sale: which == :on_sale, count: false, per_page: how_many |> max(1) |> min(48)]

    Enum.flat_map(
      listing(site_id, Map.put(assigns, :params, currency(assigns)), opts),
      & &1.items
    )
  end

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

  @doc "The products beside this one, as the seller chose, or as they are bought together."
  @spec related(String.t(), map(), Item.t(), pos_integer()) :: [Item.t()]
  def related(site_id, assigns, %{id: id}, how_many) do
    with %Visitor{} = visitor <- visitor(site_id, assigns),
         [_ | _] = ids <- related_ids(id, visitor, how_many) do
      Product
      |> Ash.Query.for_read(
        :public_shelf,
        %{language: visitor.language, among: ids, order: :best_match},
        Visitor.scope(visitor)
      )
      |> Ash.Query.load(Items.loads(visitor))
      |> Ash.read!()
      |> Items.cards(visitor)
      |> only_shown(visitor)
    else
      _none -> []
    end
  end

  defp related_ids(id, visitor, how_many) do
    load = [:related_way, :public_related]

    case MishkaCommerce.public_product(id, [load: load] ++ Visitor.scope(visitor)) do
      {:ok, %{public_related: rows, related_way: way}} ->
        rows
        |> Enum.filter(&(&1.source == way))
        |> Enum.take(how_many)
        |> Enum.map(& &1.related_product_id)

      _not_there ->
        []
    end
  end

  @doc "The options that narrow a list, each `%{name:, values:}`, and whether the price and the stock do."
  @spec filters(String.t(), map()) :: %{
          price?: boolean(),
          stock?: boolean(),
          options: [%{name: String.t(), values: [String.t()]}]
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
      visitor -> Listing.asked(visitor, params(assigns))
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

  @doc "Whether the store sells now. A paused one shows its products and sells none."
  @spec open?(String.t()) :: boolean()
  def open?(site_id) do
    match?(
      {:ok, %{state: state}} when state in [:open, :setting_up],
      MishkaCommerce.public_store_profile(tenant: site_id)
    )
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

  defp only_shown(items, %{site_id: site_id}) do
    if open?(site_id), do: items, else: Enum.map(items, &%{&1 | buy: %{&1.buy | way: :none}})
  end
end
