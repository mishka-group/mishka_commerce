# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Source do
  @moduledoc """
  What a page of the shop read once, for its head, its frame and its blocks (`MishkaCmsCore.Runtime.PageSource`): who looks, the
  collections of the menu, on the page of a product or a collection that one and the languages it is in, and on a page of buying the cart. It is
  read as the visitor and is theirs: a block takes from it only what it would have read itself, for the same site, person, language and
  currency. A page counts as seen once, and not again when it is patched.
  """

  use GuardedStruct

  alias MishkaCmsCore.Runtime.PageSource
  alias MishkaCommerce.Carts
  alias MishkaCommerce.Carts.{Shown, Thanks, Who}
  alias MishkaCommerce.Storefront.{Editions, Groups, Items, Tally, Visitor}

  @kinds %{
    "commerce:shop" => "shop",
    "commerce:product" => "product",
    "commerce:collection" => "collection"
  }
  @carts %{"commerce:cart" => :cart, "commerce:checkout" => :checkout}

  guardedstruct do
    field :visitor, struct(), enforce: true
    field :slug, String.t()
    field :variant, String.t()
    field :item, struct(), doc: "`MishkaCommerce.Storefront.Item`, on the page of a product."
    field :product, struct(), doc: "The row, with its words in this language."

    field :collection, map(),
      doc: "`MishkaCommerce.Storefront.Groups`, on the page of a collection."

    field :menu, list(), default: [], doc: "The collections of the menu, all of them."

    field :editions, list(),
      default: [],
      doc: "`MishkaCommerce.Storefront.Editions` of the product or the collection."

    field :cart, struct(),
      doc: "`MishkaCommerce.Carts.Shown`, on the page of the cart and of the checkout."

    field :thanks, struct(), doc: "`MishkaCommerce.Carts.Thanks`, on the page after an order."
    field :who, String.t(), doc: "Whose cart it is, by a name that says nobody's."
  end

  @doc "The source of a page of the shop, `missing/0` of the core when its product or collection is not there, nil for any other page."
  @spec read(map()) :: t() | :missing | nil
  def read(%{record: record, site_id: site_id} = given)
      when is_map_key(@kinds, record) and is_binary(site_id) do
    with %Visitor{} = visitor <- looks(given) do
      record
      |> of_page(visitor, given.params)
      |> with_menu()
      |> counted(visitor, @kinds[record], given.held)
    end
  end

  def read(%{record: record, site_id: site_id} = given)
      when is_map_key(@carts, record) and is_binary(site_id) do
    with %Visitor{} = visitor <- looks(given) do
      who = Who.of(site_id, given)
      cart = if who, do: Carts.shown(who, depth: @carts[record]), else: Shown.none(visitor)
      with_menu(struct!(__MODULE__, visitor: visitor, cart: cart, who: who && Who.name(who)))
    end
  end

  def read(%{record: "commerce:thanks", site_id: site_id} = given) when is_binary(site_id) do
    with %Visitor{} = visitor <- looks(given) do
      thanks = site_id |> Who.of(given) |> Thanks.of(visitor)
      with_menu(struct!(__MODULE__, visitor: visitor, thanks: thanks))
    end
  end

  def read(_another_page), do: nil

  defp looks(%{site_id: site_id, language: language, params: params, current_user: user}),
    do: Visitor.of(site_id, language, currency: params["currency"], actor: user)

  defp of_page("commerce:product", visitor, params) do
    case Items.page(visitor, params["slug"], params["variant"]) do
      {:ok, item, product} ->
        struct!(__MODULE__,
          visitor: visitor,
          slug: params["slug"],
          variant: params["variant"],
          item: item,
          product: product,
          editions: Editions.of(product.id, visitor)
        )

      :error ->
        PageSource.missing()
    end
  end

  defp of_page("commerce:collection", visitor, params) do
    case Groups.at(visitor, params["slug"]) do
      nil ->
        PageSource.missing()

      group ->
        struct!(__MODULE__,
          visitor: visitor,
          slug: group.slug,
          collection: group,
          editions: Editions.of(group.row, visitor)
        )
    end
  end

  defp of_page(_the_shop, visitor, _params), do: struct!(__MODULE__, visitor: visitor)

  defp with_menu(%__MODULE__{visitor: visitor} = source),
    do: %{source | menu: Groups.menu(visitor)}

  defp with_menu(missing), do: missing

  defp counted(%__MODULE__{} = source, visitor, kind, nil) do
    Tally.seen(visitor, kind)
    source
  end

  defp counted(source, _visitor, _kind, _held), do: source

  @doc "The collection of `source` when the page is that of one, for this visitor."
  @spec collection(term(), Visitor.t()) :: map() | nil
  def collection(%__MODULE__{collection: %{} = collection, visitor: visitor}, visitor),
    do: collection

  def collection(_no_source, _visitor), do: nil

  @doc "The collections of the menu `source` has read, for this visitor, nil when it is no page of the shop."
  @spec menu(term(), Visitor.t()) :: [Groups.t()] | nil
  def menu(%__MODULE__{menu: menu, visitor: visitor}, visitor), do: menu
  def menu(_no_source, _visitor), do: nil

  @doc "The row of the product `id` when the page is that of it, for this visitor."
  @spec product(term(), Visitor.t(), String.t()) :: struct() | nil
  def product(%__MODULE__{product: %{id: id} = product, visitor: visitor}, visitor, id),
    do: product

  def product(_no_source, _visitor, _id), do: nil

  @doc "The cart of `source`, when it is that of who looks."
  @spec cart(term(), String.t(), map()) :: Shown.t() | nil
  def cart(%__MODULE__{cart: %Shown{} = cart, who: name} = source, site_id, assigns) do
    with %Visitor{} <- visitor(source, site_id, assigns) do
      if name == name(assigns), do: cart
    end
  end

  def cart(_no_source, _site_id, _assigns), do: nil

  defp name(assigns), do: Who.name(assigns[:current_user], assigns[:visitor_key])

  @doc "The visitor of `source`, when it is the one who would be read for."
  @spec visitor(term(), String.t(), map()) :: Visitor.t() | nil
  def visitor(%__MODULE__{visitor: %{site_id: site_id} = visitor}, site_id, assigns) do
    same_language? = assigns[:language] in [nil, "", visitor.language]
    same_person? = id(visitor.actor) == id(assigns[:current_user])
    if same_language? and same_person?, do: visitor
  end

  def visitor(_no_source, _site_id, _assigns), do: nil

  defp id(%{id: id}), do: id
  defp id(_guest), do: nil

  @doc "The product of `source`, when it is the one asked for."
  @spec item(term(), Visitor.t(), String.t() | nil, term()) :: {:ok, struct()} | :error
  def item(
        %__MODULE__{item: %{} = item, visitor: visitor, slug: slug} = source,
        visitor,
        slug,
        variant
      ) do
    if source.variant == variant, do: {:ok, item}, else: :error
  end

  def item(_no_source, _visitor, _slug, _variant), do: :error
end
