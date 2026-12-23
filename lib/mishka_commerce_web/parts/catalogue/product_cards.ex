# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.ProductCards do
  @moduledoc """
  The cards of the page One product, each given the product as `MishkaCommerce.Catalogue.ProductSheet` reads it.

  A card leads to another page only while that page is there (`MishkaCommerceWeb.Shared.Pages`), so none has a link that
  goes nowhere.

  TODO: the fee of the payment, on `unit/1`, comes with the payments lane.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.{Languages, Seo}
  alias MishkaCmsCore.Runtime.Media.Picture
  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCommerce.Catalogue.Helpers.Stores
  alias MishkaCommerce.Catalogue.Kinds
  alias MishkaCommerce.Countries
  alias MishkaCommerce.Store.Helpers.ShopLanguages
  alias MishkaCommerce.Storefront.Address
  alias MishkaCommerceWeb.{Components, Design, UIAdapter}

  alias MishkaCommerceWeb.Parts.Catalogue.{
    CollectionCards,
    Margin,
    ProductRow,
    ProductWords,
    VariantRow
  }

  alias MishkaCommerceWeb.Shared.{Money, Pages}
  alias MishkaCommerceWeb.Templates.Gate

  @products "/admin/dashboard/commerce/products/"
  @most_related 4

  ## On the wide side

  @doc "The parts of a set, and what they let it sell."
  attr(:product, :map, required: true)

  @spec parts(map()) :: Phoenix.LiveView.Rendered.t()
  def parts(assigns) do
    ~H"""
    <Components.card
      title={gettext("Parts of this set")}
      sub={gettext("Sold as one product. An order takes the parts off the shelf.")}
      testid="commerce-product-parts"
      body_class="px-5 pt-2.5 pb-[18px]"
    >
      <ul class="m-0 flex list-none flex-col p-0">
        <li
          :for={part <- @product.parts}
          class="relative flex flex-wrap items-center gap-x-3 gap-y-1 border-b border-[#f0efea] py-2.5 hover:bg-[#fcfbf9]"
          data-testid="commerce-product-part"
        >
          <span class={["w-9 flex-none text-[13px] font-semibold", Components.space_font()]}>
            {Localized.number(part.quantity)} ×
          </span>
          <Components.swatch look={VariantRow.look(part.part_variant)} size={30} />
          <span class="min-w-0 flex-[1_1_140px]">
            <.link
              navigate={"/admin/dashboard/commerce/products/" <> part.part_variant.product_id}
              class="block text-[13px] font-bold text-[#17161a] no-underline [overflow-wrap:anywhere] after:absolute after:inset-0"
            >
              {ProductWords.part_name(part.part_variant)}
            </.link>
            <span class={["block text-[11px] text-[#6f6d68]", Components.mono_font()]}>
              {part.part_variant.sku}
            </span>
          </span>
          <span class={["text-[12.5px] font-semibold whitespace-nowrap", Components.space_font()]}>
            {Money.words(part.part_variant.listed.price)}
          </span>
          <span class={["min-w-[76px] text-end text-xs font-bold whitespace-nowrap", left(part)]}>
            {left_words(part)}
          </span>
        </li>
      </ul>
      <p class="mt-2.5 mb-0 text-[11.5px] font-medium text-[#6f6d68]">
        {ProductWords.set(@product)}
      </p>
    </Components.card>
    """
  end

  defp left(%{makes: 0}), do: "text-[#a53a52]"
  defp left(%{makes: nil}), do: "text-[#6f6d68]"
  defp left(_enough), do: "text-[#177a53]"

  defp left_words(%{part_variant: %{listed: %{counted?: false}}}), do: gettext("not counted")

  defp left_words(%{part_variant: %{listed: %{to_sell: units}}}),
    do: ProductRow.to_sell(units || 0)

  ## On the narrow side

  @doc "The photos, the main one large."
  attr(:product, :map, required: true)

  @spec photos(map()) :: Phoenix.LiveView.Rendered.t()
  def photos(assigns) do
    assigns = assign(assigns, :shown, Enum.filter(assigns.product.photos, & &1.picture))

    ~H"""
    <Components.card title={gettext("Photos")} testid="commerce-product-photos">
      <:tools>
        <span class="text-xs font-medium text-[#6f6d68]">{photos_words(length(@shown))}</span>
      </:tools>
      <div :if={@shown != []} class="grid grid-cols-3 gap-2">
        <div
          :for={{photo, index} <- Enum.with_index(@shown)}
          class={[
            "relative aspect-square overflow-hidden rounded-xl border border-[#ecebe6] bg-[#f2f1ec]",
            index == 0 && "col-span-2 row-span-2"
          ]}
        >
          <Picture.picture
            media={photo.picture}
            alt={photo.alt || ""}
            sizes={photo_sizes(index)}
            class={["size-full object-cover", Design.upright()]}
          />
          <span
            :if={index == 0}
            class="absolute start-2 top-2 rounded-md bg-[#17161a] px-2 py-0.5 text-[10px] font-bold text-white"
          >
            {gettext("Main")}
          </span>
        </div>
      </div>
      <div
        :if={@shown == []}
        class="flex flex-col items-center gap-1.5 rounded-xl border border-dashed border-[#dcdad3] bg-[#faf9f6] px-4 py-7 text-center"
        data-testid="commerce-product-no-photo"
      >
        <Components.swatch look={@product.listed.look} size={64} class="mb-1 rounded-[14px]!" />
        <span class="text-[13px] font-bold text-[#17161a]">{gettext("No photo yet")}</span>
        <span class="text-xs font-medium text-[#6f6d68]">
          {gettext("Until it has one it is drawn like this. It needs a photo before it can go live.")}
        </span>
      </div>
    </Components.card>
    """
  end

  defp photo_sizes(0), do: "(min-width: 1024px) 420px, 66vw"
  defp photo_sizes(_small), do: "(min-width: 1024px) 210px, 33vw"

  defp photos_words(0), do: gettext("none")

  defp photos_words(count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} photo}}\n* {{{$count} photos}}",
        count: count
      )

  @doc "Where it stands on the site, and in which languages. A press on a language sends `product_language`."
  attr(:product, :map, required: true)

  @spec site(map()) :: Phoenix.LiveView.Rendered.t()
  def site(assigns) do
    assigns =
      assign(assigns,
        languages: ProductWords.languages(assigns.product),
        slug: shown_at(assigns.product) || slug(assigns.product),
        editor: Pages.path("/commerce/products/:id/edit", id: assigns.product.id)
      )

    ~H"""
    <Components.card
      title={gettext("On the site")}
      testid="commerce-product-site"
      body_class="px-5 pt-1.5 pb-[18px]"
    >
      <.lines rows={[
        {gettext("Status"), status(@product), nil},
        {gettext("Type"), @product.type || gettext("not set"), nil},
        {gettext("Address"), @slug || gettext("none yet"), :mono}
      ]}>
        <:beside :let={row} :if={@slug}>
          <UIAdapter.copy_button
            :if={row == gettext("Address")}
            id="commerce-product-copy-address"
            value={@slug}
            label={gettext("Copy the address")}
            class={copy_class()}
          />
        </:beside>
      </.lines>
      <h3 class="mt-3 mb-0 text-xs font-medium text-[#6f6d68]">{gettext("Collections")}</h3>
      <div class="mt-1.5 flex flex-wrap gap-1.5" data-testid="commerce-product-collections">
        <.link
          :for={collection <- @product.collections}
          navigate={CollectionCards.path(collection)}
          title={in_it(collection)}
          class="no-underline"
        >
          <Components.chip icon={(collection.kind == :rule && "bolt") || "layers"}>
            <bdi>{collection.name}</bdi>
          </Components.chip>
        </.link>
        <span :if={@product.collections == []} class="text-[11.5px] font-medium text-[#6f6d68]">
          {gettext("In no collection. Buyers find it by search only.")}
        </span>
      </div>
      <h3 class="mt-3 mb-0 text-xs font-medium text-[#6f6d68]">{gettext("Languages")}</h3>
      <ul class="m-0 mt-1.5 flex list-none flex-col gap-1.5 p-0">
        <li
          :for={language <- @languages}
          class="flex flex-wrap items-center gap-2"
          data-testid={"commerce-product-language-#{language.code}"}
        >
          <span class="min-w-0 flex-[1_1_120px]">
            <span class="block text-[12.5px] font-bold text-[#17161a]">{language.name}</span>
            <span class="block text-[11px] font-medium text-[#6f6d68]">{language.note}</span>
          </span>
          <Components.action_button
            :if={language.can in [:live, :draft]}
            variant={:small}
            phx-click="product_language"
            phx-value-language={language.code}
            phx-value-state={language.can}
          >
            {press(language)}
          </Components.action_button>
          <Components.action_button
            :if={language.can == :translate and @editor}
            variant={:small}
            navigate={"#{@editor}?language=#{language.code}"}
          >
            {gettext("Translate")}
          </Components.action_button>
          <Components.state_pill
            :if={language.state != :untranslated}
            kind={:product}
            state={language.state}
          />
          <Components.pill
            :if={language.state == :untranslated}
            entry={Design.pill(:mute, gettext("Not translated yet"))}
          />
        </li>
      </ul>
      <p class="mt-2.5 mb-0 text-[11.5px] font-medium text-[#6f6d68]">
        {ProductWords.languages_note(@product)}
      </p>
    </Components.card>
    """
  end

  defp in_it(%{hidden: true}), do: gettext("Hidden from the site")
  defp in_it(%{kind: :rule}), do: gettext("Its rules put the product in it")
  defp in_it(_by_hand), do: gettext("Put in it by hand")

  defp press(%{can: :draft}), do: gettext("Set as draft")
  defp press(%{can: :live, name: name}), do: gettext("Publish in {$language}", language: name)

  defp status(%{status: :live, site_id: site_id}) do
    case SiteState.get(site_id) do
      {:ok, %{host: host}} -> gettext("Live on {$site}", site: host)
      {:error, :not_found} -> gettext("Live")
    end
  end

  defp status(%{status: status}), do: Design.entry(:product, status).label

  defp slug(%{texts: texts, site_id: site_id}) do
    slugs = Map.new(texts, &{&1.language, &1.slug})
    site_id |> ShopLanguages.to_read(Languages.primary(site_id)) |> Enum.find_value(&slugs[&1])
  end

  @doc "The whole address a buyer finds it at in the main language of the shop, nil while it is not live there."
  @spec shown_at(map()) :: String.t() | nil
  def shown_at(%{status: :live, texts: texts, site_id: site_id}) do
    [main | _others] = Languages.site(site_id)

    with %{slug: slug} when is_binary(slug) <-
           Enum.find(texts, &(&1.language == main and &1.state == :live)),
         address when is_binary(address) <-
           Address.plain(site_id, "commerce:product", main, %{"slug" => slug}) do
      Seo.absolute(address, Address.base(site_id))
    else
      _not_shown -> nil
    end
  end

  def shown_at(_product), do: nil

  @doc "The products shown beside it. `same` are those of its collections, which follow what is bought together."
  attr(:product, :map, required: true)
  attr(:same, :list, default: [])

  @spec related(map()) :: Phoenix.LiveView.Rendered.t()
  def related(assigns) do
    assigns = assign(assigns, :shown, shown(assigns.product, assigns.same))

    ~H"""
    <Components.card
      title={gettext("Shown with this product")}
      sub={related_sub(@product)}
      testid="commerce-product-related"
      body_class="px-5 pt-2 pb-[18px]"
    >
      <ul :if={@shown != []} class="m-0 flex list-none flex-col gap-0.5 p-0">
        <li
          :for={other <- @shown}
          class="relative flex items-center gap-2.5 rounded-[10px] px-1 py-1.5 hover:bg-[#fcfbf9]"
        >
          <Components.swatch look={ProductRow.look(other)} size={30} />
          <span class="min-w-0 flex-1">
            <.link
              navigate={products() <> other.id}
              class="block truncate text-[12.5px] font-bold text-[#17161a] no-underline after:absolute after:inset-0"
            >
              {ProductRow.name(other)}
            </.link>
            <span class="block truncate text-[11px] font-medium text-[#6f6d68]">
              {if other.status == :live,
                do: other.type,
                else: gettext("not on the site, so not shown")}
            </span>
          </span>
          <span class={["text-xs font-semibold whitespace-nowrap", Components.space_font()]}>
            {ProductRow.price_words(other)}
          </span>
        </li>
      </ul>
      <Components.block :if={@shown == []} class="mt-1 px-3.5 py-3">
        <span class="text-[11.5px] font-medium text-[#6f6d68]">{none_related(@product)}</span>
      </Components.block>
    </Components.card>
    """
  end

  defp products, do: @products

  defp shown(%{related_way: :hand, related: related}, _same), do: beside(related, :hand)

  defp shown(%{related: related}, same) do
    (beside(related, :bought_together) ++ same)
    |> Enum.uniq_by(& &1.id)
    |> Enum.take(@most_related)
  end

  defp beside(related, source) do
    related
    |> Enum.filter(&(&1.source == source))
    |> Enum.sort_by(& &1.position)
    |> Enum.take(@most_related)
    |> Enum.map(& &1.related_product)
  end

  defp related_sub(%{related_way: :hand}),
    do: gettext("Picked by hand, in this order. The site shows them under the product.")

  defp related_sub(_by_the_shop),
    do: gettext("Chosen by the shop: bought together, then the same collection.")

  defp none_related(%{related_way: :hand}), do: gettext("Nothing is picked yet.")

  defp none_related(_by_the_shop),
    do:
      gettext(
        "Nothing was bought together with it yet, and no other product shares a collection with it."
      )

  @doc "What one unit of the first variant leaves the store, for who may read its cost."
  attr(:product, :map, required: true)

  @spec unit(map()) :: Phoenix.LiveView.Rendered.t()
  def unit(%{product: %{variants: [first | _others]}} = assigns) do
    %{listed: %{price: price, currency: currency}} = first
    cost = Gate.open(first).cost_minor

    assigns =
      assign(assigns,
        may?: not is_struct(first.cost_minor, Ash.ForbiddenField),
        label: first.listed.label || gettext("one unit"),
        price: Money.words(price),
        cost: cost |> Stores.money(currency) |> Money.words(),
        margin: Margin.of(price, cost)
      )

    ~H"""
    <Components.card :if={@may?} title={gettext("Money on one unit")} testid="commerce-product-unit">
      <:tools>
        <span class="text-xs font-medium text-[#6f6d68]">
          {gettext("for {$variant}", variant: @label)}
        </span>
      </:tools>
      <dl class="m-0 flex flex-col text-[12.5px] font-semibold text-[#3a382f]">
        <div class="flex justify-between gap-3 py-1.5">
          <dt>{gettext("Price")}</dt>
          <dd class={["m-0", Components.space_font()]}>{@price || gettext("no price yet")}</dd>
        </div>
        <div class="flex justify-between gap-3 py-1.5">
          <dt>{gettext("What it costs to make or buy")}</dt>
          <dd class={["m-0", Components.space_font()]}>
            {(@cost && "− #{@cost}") || gettext("not set")}
          </dd>
        </div>
        <div
          :if={@margin}
          class={[
            "mt-1 flex justify-between gap-3 border-t border-[#dcdad3] pt-2 text-[13.5px] font-bold",
            (@margin.left.minor >= 0 && "text-[#177a53]") || "text-[#a53a52]"
          ]}
        >
          <dt>{gettext("Left for the store")}</dt>
          <dd class={["m-0", Components.space_font()]}>{Margin.words(@margin)}</dd>
        </div>
      </dl>
      <p class="mt-2.5 mb-0 text-[11.5px] font-medium text-[#6f6d68]">
        {gettext("The cost is yours to set for each variant; buyers never see it.")}
      </p>
    </Components.card>
    """
  end

  def unit(assigns), do: ~H""

  @doc "The parcel and the tax. `facts` are the store's (`MishkaCommerce.Catalogue.Helpers.Stores.facts/1`)."
  attr(:product, :map, required: true)
  attr(:facts, :map, required: true)

  @spec shipping(map()) :: Phoenix.LiveView.Rendered.t()
  def shipping(assigns) do
    ~H"""
    <Components.card
      title={gettext("Shipping and tax")}
      testid="commerce-product-shipping"
      body_class="px-5 pt-1.5 pb-[18px]"
    >
      <.lines rows={[
        {gettext("Kind"), kind(@product), nil},
        {gettext("Weight"), ProductWords.weights(@product), nil},
        {gettext("Ships from"), country(@facts) || gettext("not set"), nil},
        {gettext("Customs code"), @product.customs_code || gettext("none"), :mono},
        {gettext("Tax"), ProductWords.tax(@product), nil}
      ]} />
    </Components.card>
    """
  end

  defp kind(%{kind: kind}) do
    if kind == Kinds.physical(), do: gettext("Physical, it ships"), else: kind
  end

  defp country(%{home_country: code}) when is_binary(code) do
    Countries.name(code)
  end

  defp country(_not_set), do: nil

  defp copy_class,
    do:
      "group ms-1.5 inline-grid size-6 place-items-center rounded-md align-middle text-[#6f6d68] hover:bg-[#f2f1ed] hover:text-[#17161a] focus-visible:outline-2 focus-visible:outline-[#5b57d6] data-[copied]:text-[#177a53] max-sm:size-11"

  attr(:rows, :list, required: true, doc: "`{label, value, :mono | nil}`")
  slot(:beside, doc: "after a value, given its label")

  defp lines(assigns) do
    ~H"""
    <dl class="m-0">
      <div
        :for={{label, value, look} <- @rows}
        class="flex items-baseline justify-between gap-3 border-b border-[#f0efea] py-2.5 text-[12.5px]"
      >
        <dt class="flex-none font-medium text-[#6f6d68]">{label}</dt>
        <dd class={[
          "m-0 min-w-0 text-end font-bold [overflow-wrap:anywhere] text-[#17161a]",
          look == :mono && [Components.mono_font(), "font-medium!"]
        ]}>
          {value}{render_slot(@beside, label)}
        </dd>
      </div>
    </dl>
    """
  end
end
