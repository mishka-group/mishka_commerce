# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Pages do
  @moduledoc """
  The pages a store starts with. Each is a page of the site as any other, made of the blocks of the kit, so a seller changes it in
  the page builder; what it shows is written in its `extra` (`"record" => "commerce:product"`), so it is found wherever it is moved
  (`MishkaCommerce.Storefront.Address`). One page answers every language of the site, as it holds blocks and no text of its own.

  `definitions/1` is what `MishkaCommerce.Provision` writes for a site that lacks them, and what the CMS compares a site's own with
  when it offers a newer one. A page somebody has is never written over.

  The cart, the checkout and the thanks show what is the visitor's own (`MishkaCommerce.Carts`), and four open by the key in their address,
  from a link in an email (`MishkaCommerce.Mail.LinkPages`). All of these are kept out of every search engine. A key is captured as `:token`,
  the name by which the CMS knows that an address is a secret.

  Who keeps the storefront may have no right to the CMS's own pages, and still sees here which of the shop's are there.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized

  alias MishkaCmsCore.Runtime.{
    Languages,
    Page,
    PageProvision,
    PageSamples,
    SiteLayout,
    Translations
  }

  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCommerce.Storefront.{Address, BlockSource, Keeper, Kit, Words}

  @typedoc "The site the pages are for: its row, or its id and its name."
  @type site :: %{:id => String.t(), :name => String.t(), optional(atom()) => term()}

  @shop "/:#{Languages.capture()}/shop"
  @pages [
    %{
      record: "commerce:shop",
      name: "Shop",
      title: "Shop",
      path: @shop,
      description: "Every product of the shop, with its search and its filters",
      blocks: [
        "commerce-search-box",
        "commerce-filters",
        "commerce-product-list",
        "commerce-collection-list"
      ]
    },
    %{
      record: "commerce:product",
      name: "Shop product",
      title: "Product",
      path: "#{@shop}/:slug",
      description: nil,
      blocks: ["commerce-product", "commerce-related-products"]
    },
    %{
      record: "commerce:collection",
      name: "Shop collection",
      title: "Collection",
      path: "#{@shop}/c/:slug",
      description: nil,
      blocks: ["commerce-collection", "commerce-filters", "commerce-product-list"]
    },
    %{
      record: "commerce:cart",
      name: "Shop cart",
      title: "Your cart",
      path: "#{@shop}/cart",
      description: nil,
      blocks: ["commerce-cart", "commerce-cart-summary", "commerce-cart-code"]
    },
    %{
      record: "commerce:checkout",
      name: "Shop checkout",
      title: "Checkout",
      path: "#{@shop}/checkout",
      description: nil,
      blocks: [
        "commerce-checkout-contact",
        "commerce-checkout-address",
        "commerce-checkout-delivery",
        "commerce-cart-summary",
        "commerce-cart-code",
        "commerce-checkout-pay"
      ]
    },
    %{
      record: "commerce:thanks",
      name: "Shop thanks",
      title: "Thank you",
      path: "#{@shop}/checkout/thanks",
      description: nil,
      blocks: ["commerce-thanks-note", "commerce-order-lines"]
    },
    %{
      record: "commerce:order_link",
      name: "Shop order",
      title: "Your order",
      path: "#{@shop}/order/:token",
      description: nil,
      blocks: [
        "commerce-order",
        "commerce-order-track",
        "commerce-order-lines",
        "commerce-order-return"
      ]
    },
    %{
      record: "commerce:pay_link",
      name: "Shop pay an order",
      title: "Pay now",
      path: "#{@shop}/pay/:token",
      description: nil,
      blocks: ["commerce-order-pay", "commerce-order-lines"]
    },
    %{
      record: "commerce:stop_link",
      name: "Shop emails",
      title: "Our emails",
      path: "#{@shop}/emails/:token",
      description: nil,
      blocks: ["commerce-emails-stop"]
    },
    %{
      record: "commerce:back_in_stock_link",
      name: "Shop back in stock",
      title: "Back in stock",
      path: "#{@shop}/back-in-stock/:token",
      description: nil,
      blocks: ["commerce-back-in-stock"]
    }
  ]
  @behind_links [
    "commerce:order_link",
    "commerce:pay_link",
    "commerce:stop_link",
    "commerce:back_in_stock_link"
  ]
  @own ["commerce:cart", "commerce:checkout", "commerce:thanks"]
  @needs %{
    "commerce:shop" => ["commerce-buy-button"],
    "commerce:collection" => ["commerce-buy-button"],
    "commerce:product" => ["commerce-buy-button"],
    "commerce:cart" => ["commerce-cart", "commerce-cart-summary"],
    "commerce:checkout" => [
      "commerce-checkout-contact",
      "commerce-checkout-address",
      "commerce-checkout-delivery",
      "commerce-checkout-pay"
    ]
  }
  @unindexed [%{tag: "meta", attrs: %{"name" => "robots"}, content: "noindex, nofollow"}]

  @doc "The kinds of page the shop has, in their order, with the blocks each starts with."
  @spec kinds() :: [%{record: String.t(), title: String.t(), blocks: [String.t()]}]
  def kinds, do: Enum.map(@pages, &Map.take(&1, [:record, :title, :blocks]))

  @doc "The records of the pages that show what is the visitor's own: their cart, their checkout and their thanks."
  @spec own() :: [String.t()]
  def own, do: @own

  @doc "The titles and descriptions the pages are made with, which are keys of the shop's words."
  @spec first_words() :: [String.t()]
  def first_words,
    do: for(page <- @pages, text <- [page.title, page.description], is_binary(text), do: text)

  @doc "The words the pages ask for in their own templates, beside those of their blocks (`MishkaCommerce.Storefront.Kit.keys/0`)."
  @spec keys() :: [String.t()]
  def keys,
    do:
      for(
        page <- @pages,
        key <- Translations.keys(template(page.record, "")),
        uniq: true,
        do: key
      )

  @doc "The pages as a page create takes them, for this site."
  @spec definitions(site()) :: [map()]
  def definitions(%{id: site_id, name: site}) do
    layout_id = SiteLayout.layout_id(site_id)

    for page <- @pages do
      page
      |> Map.take([:name, :title, :path, :description])
      |> Map.merge(%{
        extra: %{"record" => page.record},
        format: :heex,
        template: template(page.record, site),
        layout_id: layout_id,
        active: true
      })
      |> unlisted(page.record)
    end
  end

  defp unlisted(page, record) when record in @behind_links or record in @own,
    do: Map.put(page, :seo_tags, @unindexed)

  defp unlisted(page, _record), do: page

  @doc "Those of `definitions/1` the site has none of, wherever a person moved the ones it has: what a run of the installer writes."
  @spec missing(site()) :: [map()]
  def missing(%{id: site_id} = site) do
    there = Enum.map(kept(site_id), & &1.extra["record"])
    Enum.reject(definitions(site), &(&1.extra["record"] in there))
  end

  defp template("commerce:shop", site) do
    """
    <div class="flex w-full flex-col gap-8 py-12">
    #{block("commerce-paused-note", site)}
      <header class="flex flex-col gap-5">
        <div class="flex items-center justify-between gap-4">
          <h1 class="text-4xl leading-tight font-bold text-fg dark:text-fg-dark"><bdi>{t("Shop")}</bdi></h1>
    #{buyer("commerce-cart-icon", site)}
        </div>
        <div class="max-w-xl">
    #{block("commerce-search-box", site, :visitor)}
        </div>
      </header>
    #{block("commerce-filters", site, :visitor)}
    #{selling("commerce-product-list", site)}
    #{block("commerce-collection-list", site, :visitor, ~s| which="menu" heading={t("Collections")}|)}
    #{foot(site)}
    </div>
    """
  end

  defp template("commerce:product", site) do
    """
    <div class="flex w-full flex-col gap-16 py-10">
      <div class="flex flex-col gap-4">
    #{buyer("commerce-cart-icon", site)}
    #{block("commerce-paused-note", site)}
    #{selling("commerce-product", site, " several={true}")}
      </div>
    #{selling("commerce-related-products", site)}
    #{foot(site)}
    </div>
    """
  end

  defp template("commerce:collection", site) do
    """
    <div class="flex w-full flex-col gap-8 py-12">
    #{buyer("commerce-cart-icon", site)}
    #{block("commerce-paused-note", site)}
    #{block("commerce-collection", site, :visitor)}
    #{block("commerce-filters", site, :visitor)}
    #{selling("commerce-product-list", site)}
    #{foot(site)}
    </div>
    """
  end

  defp template("commerce:cart", site) do
    """
    <div class="mx-auto grid w-full max-w-5xl items-start gap-8 py-12 lg:grid-cols-[minmax(0,1fr)_22rem]">
      <div class="min-w-0">
    #{buyer("commerce-cart", site)}
      </div>
      <div class="flex min-w-0 flex-col gap-6">
    #{buyer("commerce-cart-summary", site)}
    #{buyer("commerce-cart-code", site)}
    #{block("commerce-policy-links", site, :visitor)}
      </div>
    </div>
    """
  end

  defp template("commerce:checkout", site) do
    """
    <div class="mx-auto grid w-full max-w-5xl items-start gap-6 py-12 lg:grid-cols-[minmax(0,1fr)_22rem]">
      <h1 class="text-4xl leading-tight font-bold text-fg lg:col-span-2 dark:text-fg-dark"><bdi>{t("Checkout")}</bdi></h1>
      <div class="flex min-w-0 flex-col gap-6">
    #{buyer("commerce-checkout-contact", site)}
    #{buyer("commerce-checkout-address", site)}
    #{buyer("commerce-checkout-delivery", site)}
      </div>
      <div class="flex min-w-0 flex-col gap-6 lg:row-span-2">
    #{buyer("commerce-cart-summary", site)}
    #{buyer("commerce-cart-code", site)}
      </div>
      <div class="flex min-w-0 flex-col gap-6">
    #{buyer("commerce-checkout-pay", site)}
    #{block("commerce-policy-links", site, :visitor)}
      </div>
    </div>
    """
  end

  defp template("commerce:thanks", site) do
    """
    <div class="mx-auto flex w-full max-w-xl flex-col gap-8 py-12">
    #{buyer("commerce-thanks-note", site)}
    #{behind_link("commerce-order-lines", site)}
    </div>
    """
  end

  defp template("commerce:" <> _behind_a_link = record, site) do
    %{blocks: blocks} = Enum.find(@pages, &(&1.record == record))

    """
    <div class="mx-auto flex w-full max-w-xl flex-col gap-8 py-12">
    #{Enum.map_join(blocks, "\n", &behind_link(&1, site))}
    </div>
    """
  end

  defp foot(site) do
    """
      <div class="flex flex-wrap items-center justify-between gap-4 border-t border-edge pt-6 dark:border-edge-dark">
    #{block("commerce-policy-links", site, :visitor)}
    #{block("commerce-currency-pick", site, :visitor)}
      </div>\
    """
  end

  defp block(name, site), do: ~s(  <.component component_name="#{name}" site="#{site}" />)

  defp block(name, site, :visitor, more \\ "") do
    """
      <.component
        component_name="#{name}"
        site="#{site}"#{more}
        language={@page.language}
        params={@query_params}
        current_user={assigns[:current_user]}
        page_source={assigns[:page_source]}
      />\
    """
  end

  defp buyer(name, site), do: drawn_for(name, site, ~s|"#{name}"|, "")

  defp drawn_for(name, site, id, more) do
    """
      <.component
        component_name="#{name}"
        site="#{site}"
        id={#{id}}#{more}
        language={@page.language}
        params={@query_params}
        current_user={assigns[:current_user]}
        page_source={assigns[:page_source]}
        visitor_key={assigns[:visitor_key]}
        client_request={assigns[:client_request]}
      />\
    """
  end

  defp selling(name, site, more \\ "") do
    """
      <.component
        component_name="#{name}"
        site="#{site}"
        language={@page.language}
        params={@query_params}
        current_user={assigns[:current_user]}
        page_source={assigns[:page_source]}
      >
        <:buy :let={item}>
    #{drawn_for("commerce-buy-button", site, ~s|"#{name}-buy-" <> item.id|, " item={item}" <> more)}
        </:buy>
      </.component>\
    """
  end

  defp behind_link(name, site) do
    """
      <.component
        component_name="#{name}"
        site="#{site}"
        language={@page.language}
        page_source={assigns[:page_source]}
        preview={assigns[:preview_state]}
      />\
    """
  end

  ## As the admin sees them

  @doc """
  The pages of a store in `language`: each kind of `kinds/0` with its address, `{product}` where that of a record comes, the
  blocks on it and whether it is `:shown`, `:stopped` or `:missing`.
  """
  @spec rows(String.t(), String.t()) :: [map()]
  def rows(site_id, language) do
    for %{record: record, page: page} = kind <- all(site_id) do
      %{
        id: record,
        page_id: page && page.id,
        title: if(page, do: page.title, else: kind.title),
        description: page && page.description,
        path: shown_path(kind, language, site_id),
        blocks: if(page, do: BlockSource.dependencies(page.template), else: kind.blocks),
        state: state(page)
      }
    end
  end

  defp state(nil), do: :missing
  defp state(%{active: true}), do: :shown
  defp state(_stopped), do: :stopped

  defp shown_path(%{record: record} = kind, language, site_id) do
    path =
      if kind.page, do: kind.page.path, else: Enum.find(@pages, &(&1.record == kind.record)).path

    path
    |> Address.filled(language, %{"slug" => "record-slug", "token" => "record-slug"}, site_id)
    |> to_string()
    |> String.replace("record-slug", "{#{captured(record)}}")
  end

  defp captured(record) when record in @behind_links, do: "token"
  defp captured("commerce:" <> what), do: what

  @doc "The pages of a store as they are now, each kind of `kinds/0` with its `page`, nil when there is none, shown or not."
  @spec all(String.t()) :: [map()]
  def all(site_id) do
    rows = kept(site_id)

    for kind <- kinds(),
        do: Map.put(kind, :page, Enum.find(rows, &(&1.extra["record"] == kind.record)))
  end

  @doc "The pages of buying that are shown without a block a buyer needs there, each with those it lacks."
  @spec incomplete(String.t()) :: [
          %{record: String.t(), title: String.t(), blocks: [String.t()]}
        ]
  def incomplete(site_id) do
    for %{record: record, page: %{active: true} = page} <- all(site_id),
        blocks = Map.get(@needs, record, []) -- BlockSource.dependencies(page.template),
        blocks != [],
        do: %{record: record, title: page.title, blocks: blocks}
  end

  @doc "What a buyer misses without this block, as a seller says it."
  @spec missed(String.t()) :: String.t()
  def missed("commerce-buy-button"), do: gettext("the button that puts something in the cart")
  def missed("commerce-cart"), do: gettext("the list of what is in the cart")
  def missed("commerce-cart-summary"), do: gettext("the total, with the way to the checkout")
  def missed("commerce-checkout-contact"), do: gettext("the fields for the email")
  def missed("commerce-checkout-address"), do: gettext("the fields for the address")
  def missed("commerce-checkout-delivery"), do: gettext("the choice of delivery")
  def missed("commerce-checkout-pay"), do: gettext("the button to pay")

  @doc "What pages of `incomplete/1` lack, in one sentence each."
  @spec lacks(map()) :: String.t()
  def lacks(%{title: title, blocks: blocks}) do
    gettext("Your page {$page} does not have {$blocks}.",
      page: title,
      blocks: blocks |> Enum.map(&missed/1) |> Localized.list()
    )
  end

  defp kept(site_id) do
    records = Enum.map(@pages, & &1.record)

    Page
    |> Ash.Query.for_read(:read_any, %{}, authorize?: false)
    |> Ash.Query.filter(site_id == ^site_id and fragment("?->>'record'", extra) in ^records)
    |> Ash.Query.select([
      :id,
      :site_id,
      :name,
      :title,
      :path,
      :description,
      :template,
      :active,
      :extra,
      :section,
      :priority,
      :updated_at
    ])
    |> Ash.Query.sort(active: :desc, priority: :desc, inserted_at: :asc)
    |> Ash.read!(authorize?: false)
  end

  @doc """
  Puts the page `record` as a new shop has it beside the one of the store, as a draft in the page builder, for a person who misses a block on
  theirs. The page visitors see is not touched: the seller looks at the draft, and publishes it or not. `:waiting` when such a draft is there
  already.
  """
  @spec draft(map(), String.t(), String.t()) :: {:ok, :drafted | :waiting} | {:error, term()}
  def draft(actor, site_id, record) do
    with :ok <- Keeper.check(actor, site_id),
         {:ok, %{name: name}} <- SiteState.get(site_id),
         %{page: %Page{} = page} <- Enum.find(all(site_id), &(&1.record == record)) do
      if Kit.bring!(site_id) != [], do: :ok = Words.ensure!(site_id)

      %{id: site_id, name: name}
      |> definitions()
      |> Enum.find(&(&1.extra["record"] == record))
      |> Map.merge(%{path: page.path, section: page.section})
      |> then(&PageSamples.offer!(site_id, [&1], label: gettext("Page of the shop")))
      |> case do
        %{drafted: [_one]} -> {:ok, :drafted}
        %{waiting: [_one]} -> {:ok, :waiting}
        _cannot -> {:error, :no_draft}
      end
    else
      {:error, error} -> {:error, error}
      _no_page -> {:error, :missing}
    end
  end

  @doc "What a person reads once the draft of a page is there."
  @spec draft_said() :: String.t()
  def draft_said do
    gettext(
      "A draft is in the page builder. Open the page there, look at the draft and publish it. Visitors see your page until then."
    )
  end

  @doc "Shows a page of the shop to visitors or stops it, as `actor`, who keeps the storefront (`MishkaCommerce.Storefront.Keeper`)."
  @spec show(map(), struct(), boolean()) :: {:ok, struct()} | {:error, term()}
  def show(actor, %Page{id: id, site_id: site_id}, shown?) do
    with :ok <- Keeper.check(actor, site_id),
         {:ok, %{site_id: ^site_id, extra: %{"record" => "commerce:" <> _what}} = page} <-
           Ash.get(Page, id, action: :master_get, authorize?: false) do
      page
      |> Ash.Changeset.for_update(:master_update, %{active: shown?},
        actor: actor,
        authorize?: false
      )
      |> Ash.update()
    else
      {:error, error} -> {:error, error}
      {:ok, _of_another} -> {:error, Ash.Error.Forbidden.exception([])}
    end
  end

  @doc """
  Writes the page `record` as it was at first, for a store whose own was deleted or that is older than the page, as `actor`. The blocks it
  stands on come with it, and their words, where the store has none.
  """
  @spec again(map(), String.t(), String.t()) :: {:ok, struct()} | {:error, term()}
  def again(actor, site_id, record) do
    with :ok <- Keeper.check(actor, site_id),
         {:ok, %{name: name}} <- SiteState.get(site_id),
         %{} = page <-
           Enum.find(missing(%{id: site_id, name: name}), &(&1.extra["record"] == record)) do
      if Kit.bring!(site_id) != [], do: :ok = Words.ensure!(site_id)

      page
      |> Map.merge(%{section: "commerce", site_id: site_id})
      |> PageProvision.serving_all_languages()
      |> then(&write(actor, site_id, &1))
    else
      {:error, error} -> {:error, error}
      _there -> {:error, :there}
    end
  end

  @doc "Writes a page of the shop with `attrs`, as `actor`, who keeps the storefront."
  @spec write(map(), String.t(), map()) :: {:ok, struct()} | {:error, term()}
  def write(actor, site_id, attrs) do
    with :ok <- Keeper.check(actor, site_id) do
      Page
      |> Ash.Changeset.for_create(:master_create, Map.put(attrs, :site_id, site_id),
        actor: actor,
        authorize?: false
      )
      |> Ash.create()
    end
  end

  @doc "Where a visitor finds a page in `language`; for the page of a product, that of the shop's newest one is not asked."
  @spec address(String.t(), String.t(), String.t()) :: String.t() | nil
  def address(site_id, record, language), do: Address.plain(site_id, record, language, %{})
end
