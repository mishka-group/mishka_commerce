# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.Editor.Cards do
  @moduledoc """
  The cards of the product editor, drawn inside its form (the `:body` slot), each around a group of
  `MishkaCommerce.Catalogue.Fragments.ProductForm`.

  A new product shows its name, its price and its photos. The rest is folded, each card with one line that says what it holds,
  so a draft is a name, a price and Save. A saved product shows everything.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.Look
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerceWeb.{Components, Design, Slots}
  alias MishkaCommerceWeb.FieldTypes.CustomFields
  alias MishkaCommerceWeb.FieldTypes.ProductDraft.{Grid, Words}
  alias MishkaCommerceWeb.Parts.Catalogue.CollectionCards
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.{Draft, Held, SetWords}
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.Words, as: Say
  alias MishkaCommerceWeb.Shared.Pages
  alias MishkaCommerceWeb.UIAdapter
  alias MishkaGervaz.Form.Web.Live
  alias Phoenix.LiveView.JS

  @most 8

  attr(:form, :map, required: true, doc: "the form as the `:body` slot gives it")
  attr(:product, :any, default: nil, doc: "the saved product, as `ProductSheet` reads it")
  attr(:about, :map, required: true, doc: "what the page handed the form of its store")
  attr(:user, :any, required: true)
  attr(:held, :integer, default: 0, doc: "the units open orders hold")

  @doc "Every card, in two columns, and one on a narrow page."
  def cards(%{form: %{state: state}} = assigns) do
    assigns =
      assign(assigns,
        state: state,
        ready?: not is_nil(state.form),
        new?: is_nil(assigns.product),
        problems: Held.problems(state),
        draft: Draft.held(state),
        many?: match?([_main, _another | _more], assigns.about.languages)
      )

    ~H"""
    <div class="flex flex-col gap-4">
      <.problems :if={@problems != []} problems={@problems} />
      <Components.banner
        :if={@about.retype?}
        tone={:warn}
        icon="key"
        title={gettext("Type the key or password again")}
        testid="commerce-editor-retype"
      >
        {gettext(
          "A key or a password is never kept with changes that are not saved. The rest is back as you typed it."
        )}
      </Components.banner>
      <.kept :if={@ready? and @about.kept} about={@about} product={@product} myself={@form.myself} />

      <div class="grid grid-cols-[minmax(0,1.65fr)_minmax(0,1fr)] items-start gap-4 max-[980px]:grid-cols-1">
        <div class="flex min-w-0 flex-col gap-4">
          <Components.card
            title={gettext("Name and text")}
            sub={
              (@many? &&
                 gettext(
                   "{$store} has one text for each language. Buyers see the one of their language.",
                   store: @about.store
                 )) || nil
            }
            testid="commerce-editor-card-words"
          >
            <:tools>
              <.languages :if={@many?} about={@about} draft={@draft} />
            </:tools>
            <Live.group form={@form} name={:words} />
          </Components.card>

          <Components.card
            title={
              if Draft.live(@draft["options"]) == [],
                do: gettext("Price and variants"),
                else: gettext("Options and variants")
            }
            sub={Say.variants(@state)}
            testid="commerce-editor-card-variants"
          >
            <:tools>
              <Components.action_button
                :if={@ready? and Grid.room?(@state)}
                id="commerce-editor-option-add"
                variant={:small}
                icon="plus"
                phx-click="editor"
                phx-target={@form.myself}
                phx-value-op="option_add"
                data-testid="commerce-editor-option-add"
              >
                {gettext("Add an option")}
              </Components.action_button>
            </:tools>
            <Live.group form={@form} name={:variants} />
            <div class="mt-3 flex flex-wrap justify-between gap-x-5 gap-y-1 text-[11.5px] font-medium text-[#6f6d68]">
              <span>{Say.money(@state)}</span>
              <.link
                :if={!@new? and Pages.path("/commerce/stock")}
                navigate={Pages.path("/commerce/stock")}
                class="font-bold text-[#4f4bcc] no-underline hover:underline"
              >
                {gettext("Change stock on the Stock page")}
              </.link>
            </div>
          </Components.card>

          <Components.card
            title={gettext("Photos")}
            sub={Say.photos(@state)}
            testid="commerce-editor-card-photos"
          >
            <Live.group form={@form} name={:photos} />
          </Components.card>

          <.fold
            id="commerce-editor-fold-set"
            title={gettext("A set of other products")}
            sub={set_line(@draft)}
            open?={@draft["parts"] != []}
          >
            <p
              :if={Draft.live(@draft["options"]) != []}
              class="m-0 text-[12px] font-medium text-[#8a5a00]"
            >
              {gettext(
                "A set is one variant, and this product has options. Take the options away first."
              )}
            </p>
            <Live.group form={@form} name={:parts} />
            <UIAdapter.info :if={@draft["parts"] != []} content={SetWords.price(@state)} />
            <UIAdapter.info :if={@draft["parts"] != []} content={SetWords.stock(@state)} />
            <Slots.place name="commerce:product_edit:set" user={@user} record={@product} />
          </.fold>

          <Components.card
            :if={CustomFields.of_product?(@state)}
            title={gettext("Custom fields")}
            sub={gettext("What your store asks of a product beside the usual.")}
            testid="commerce-editor-card-custom"
          >
            <Live.group form={@form} name={:custom} />
          </Components.card>

          <Slots.place name="commerce:product_edit:sections" user={@user} record={@product} />

          <section
            :if={@product}
            class="flex flex-wrap items-center gap-4 rounded-2xl border border-[#f0d5dc] bg-white p-5"
            data-testid="commerce-editor-delete-card"
          >
            <div class="min-w-0 flex-[1_1_300px]">
              <h2 class={[
                "m-0 text-base font-semibold text-[#a23a52]",
                Components.space_font()
              ]}>
                {gettext("Delete this product")}
              </h2>
              <p class="m-0 mt-0.5 text-xs font-medium text-[#6f6d68]">{delete_words(@held)}</p>
            </div>
            <Components.action_button
              variant={:danger}
              icon="trash"
              phx-click="delete"
              disabled={@held > 0}
              data-testid="commerce-editor-delete"
            >
              {gettext("Delete product")}
            </Components.action_button>
          </section>
        </div>

        <div class="flex min-w-0 flex-col gap-4">
          <Components.card title={gettext("Status")} testid="commerce-editor-card-status">
            <div class="flex flex-col gap-3 [&_[data-role=gervaz-choice-cards]]:grid-cols-1! [&_[id$=status\_to-label]]:sr-only">
              <Live.group form={@form} name={:status} />
              <.missing :if={@ready?} state={@state} />
              <div class="flex items-center justify-between gap-3 text-[12px] font-medium text-[#6f6d68]">
                <span>{gettext("Store")}</span>
                <UIAdapter.chip label={"#{@about.store} · #{@about.currency}"} />
              </div>
            </div>
          </Components.card>

          <.fold
            id="commerce-editor-fold-tile"
            title={gettext("Tile")}
            sub={gettext("What stands for it in lists, and in the shop while it has no photo.")}
            open?={!@new?}
          >
            <div class="flex items-center gap-3" data-testid="commerce-editor-tile">
              <Components.swatch look={tile(@draft, @state)} size={56} class="rounded-[14px]!" />
              <span class="text-[12px] leading-[1.5] font-medium text-[#6f6d68]">
                {(@draft["photos"] == [] &&
                    gettext("It has no photo, so this is what people see.")) ||
                  gettext("It has a photo, which is shown instead of the tile.")}
              </span>
            </div>
            <Live.group form={@form} name={:tile} />
          </.fold>

          <.fold
            id="commerce-editor-fold-where"
            title={gettext("Where it shows")}
            sub={gettext("Its type, and the pages of the site it is listed on.")}
            open?={!@new?}
          >
            <Live.group form={@form} name={:where} />
            <div :if={@about.automatic != []} data-testid="commerce-editor-by-rule">
              <div class="text-[12px] font-bold text-[#3a382f]">
                {gettext("Automatic collections, as it is saved now")}
              </div>
              <ul class="m-0 mt-1.5 flex list-none flex-col gap-1.5 p-0">
                <li
                  :for={{collection, in?} <- @about.automatic}
                  class="flex items-center gap-2.5 rounded-[10px] bg-[#faf9f6] px-3 py-2"
                >
                  <Components.tile icon="bolt" tone={(in? && :info) || :mute} size={26} />
                  <span class="min-w-0 flex-1">
                    <.link
                      navigate={CollectionCards.path(collection)}
                      class="block truncate text-[12.5px] font-bold text-[#17161a]"
                    >
                      <bdi>{collection.name}</bdi>
                    </.link>
                    <span class="block text-[11px] font-medium text-[#6f6d68]">
                      {CollectionCards.rules(collection)}
                    </span>
                  </span>
                  <Components.pill entry={in_it(in?)} class="flex-none" />
                </li>
              </ul>
            </div>
          </.fold>

          <.fold
            id="commerce-editor-fold-beside"
            title={gettext("Shown with this product")}
            sub={gettext("What the site shows under it, 8 products at most.")}
            open?={!@new?}
          >
            <Live.group form={@form} name={:beside} />
            <p class="m-0 text-[11.5px] leading-[1.5] font-medium text-[#6f6d68]">
              {Say.beside(@state)}
            </p>
            <Slots.place name="commerce:product_edit:related" user={@user} record={@product} />
          </.fold>

          <.fold
            :if={Say.goods?(@state)}
            id="commerce-editor-fold-stock"
            title={gettext("Stock rules")}
            sub={gettext("Whether it is counted, and what buyers can do once it is sold out.")}
            open?={!@new?}
          >
            <div class="contents [&_[data-role=gervaz-choice-cards]]:grid-cols-1!">
              <Live.group form={@form} name={:stock} />
            </div>
            <p
              :if={said = Say.sold_out(@state)}
              class="m-0 text-[11.5px] leading-[1.5] font-medium text-[#6f6d68]"
            >
              {said}
            </p>
            <Slots.place name="commerce:product_edit:sold_out" user={@user} record={@product} />
          </.fold>

          <.fold
            id="commerce-editor-fold-listing"
            title={gettext("Search listing")}
            sub={gettext("Its address, and how a search engine shows it.")}
            open?={!@new?}
          >
            <Live.group form={@form} name={:listing} />
          </.fold>

          <.fold
            id="commerce-editor-fold-kind"
            title={gettext("Kind, shipping and tax")}
            sub={gettext("Goods, a service or something else, and whether it is taxed.")}
            open?={!@new?}
          >
            <div class="contents [&_[data-role=gervaz-choice-cards]]:grid-cols-1!">
              <Live.group form={@form} name={:kind} />
            </div>
          </.fold>
        </div>
      </div>

      <.unsaved :if={@state.dirty?} state={@state} new?={@new?} />
    </div>
    """
  end

  defp tile(draft, state),
    do: Look.of(%{Draft.facts(draft, Held.chosen(state)) | main: nil})

  defp in_it(true), do: Design.pill(:ok, gettext("It is in"))
  defp in_it(false), do: Design.pill(:mute, gettext("Not in it"))

  defp set_line(%{"parts" => []}) do
    gettext(
      "Products of the store sold together as one, such as a starter set. Its stock is what the parts allow."
    )
  end

  defp set_line(%{"parts" => parts}) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} part. Sold as one product. An order takes the parts off the shelf.}}\n* {{{$count} parts. Sold as one product. An order takes the parts off the shelf.}}",
      count: length(parts)
    )
  end

  defp delete_words(0) do
    gettext(
      "It leaves the site, every collection and the lists. Orders keep their lines. This cannot be undone."
    )
  end

  defp delete_words(held) do
    gettext(
      ".input {$count :number}\n.match $count\none {{Open orders hold {$count} unit of it. It cannot be deleted before it is shipped; archive it instead.}}\n* {{Open orders hold {$count} units of it. It cannot be deleted before they are shipped; archive it instead.}}",
      count: held
    )
  end

  attr(:id, :string, required: true)
  attr(:title, :string, required: true)
  attr(:sub, :string, default: nil)

  attr(:open?, :boolean,
    default: false,
    doc: "how it starts; the reader opens and closes it after"
  )

  slot(:inner_block, required: true)

  @doc "A card that folds. It stays as the reader leaves it while the form changes around it."
  def fold(assigns) do
    ~H"""
    <details
      id={@id}
      open={@open?}
      phx-mounted={JS.ignore_attributes(["open"])}
      class={["group/fold min-w-0", Components.surface()]}
      data-testid={@id}
    >
      <summary class="flex cursor-pointer list-none items-center gap-3 rounded-2xl px-5 py-[18px] focus-visible:outline-2 focus-visible:outline-[#5b57d6] [&::-webkit-details-marker]:hidden">
        <span class="min-w-0 flex-1">
          <span
            role="heading"
            aria-level="2"
            class={[
              "block text-base font-semibold tracking-[-0.01em] text-[#17161a]",
              Components.space_font()
            ]}
          >
            {@title}
          </span>
          <span :if={@sub} class="mt-0.5 block text-xs font-medium text-[#6f6d68]">{@sub}</span>
        </span>
        <UIAdapter.glyph
          name="chevd"
          size={16}
          class="text-[#8a877f] transition-transform group-open/fold:rotate-180"
        />
      </summary>
      <div class="flex flex-col gap-3 px-5 pb-5">{render_slot(@inner_block)}</div>
    </details>
    """
  end

  attr(:about, :map, required: true)
  attr(:draft, :map, required: true)

  defp languages(assigns) do
    assigns = assign(assigns, :texts, assigns.draft["texts"])

    ~H"""
    <div
      role="group"
      aria-label={gettext("Language of the texts")}
      class="flex max-w-full gap-[3px] overflow-x-auto rounded-[11px] border border-[#ecebe6] bg-[#f6f5f2] p-[3px]"
      data-testid="commerce-editor-languages"
    >
      <button
        :for={language <- @about.languages}
        :if={words = @texts[language] || %{}}
        type="button"
        aria-pressed={to_string(language == @about.language)}
        phx-click="language"
        phx-value-language={language}
        data-testid={"commerce-editor-show-#{language}"}
        class="flex h-8 flex-none cursor-pointer items-center gap-1.5 rounded-[8px] border-0 bg-transparent px-3 text-[12px] font-bold whitespace-nowrap text-[#5c5a54] aria-pressed:bg-white aria-pressed:text-[#17161a] aria-pressed:shadow-[0_1px_2px_rgba(30,28,24,0.08)] max-[640px]:h-11 focus-visible:outline-2 focus-visible:outline-[#5b57d6]"
      >
        <span
          :if={language != hd(@about.languages)}
          aria-hidden="true"
          class={["size-1.5 rounded-full", dot(words, language, hd(@about.languages))]}
        />
        {Languages.name(language)}
        <span
          :for={lacks <- [Words.lacks(words) + Draft.unworded(@draft, language)]}
          :if={language != hd(@about.languages) and lacks > 0}
          class="rounded-[20px] bg-[#fdf3dc] px-1.5 text-[10.5px] font-bold text-[#8a5a00]"
        >
          {gettext("{$count} missing", count: lacks)}
        </span>
      </button>
    </div>
    """
  end

  defp dot(words, language, main) do
    case Words.language_state(words, language, main) do
      :live -> "bg-[#1f9d6b]"
      :draft -> "bg-[#e0a23a]"
      _none -> "bg-[#a8a5a0]"
    end
  end

  attr(:problems, :list, required: true)

  defp problems(assigns) do
    assigns =
      assign(assigns,
        count: length(assigns.problems),
        shown: Enum.take(assigns.problems, @most)
      )

    ~H"""
    <div
      id="commerce-editor-problems"
      role="alert"
      tabindex="-1"
      class="scroll-mt-24 outline-none rounded-[14px] border border-[#f0d5dc] bg-[#fbeef1] px-4 py-3"
      data-testid="commerce-editor-problems"
    >
      <div class="flex items-center gap-2 text-[13px] font-bold text-[#a23a52]">
        <UIAdapter.glyph name="warn" size={15} />{Say.more_to_look_at(@count)}
      </div>
      <ul class="m-0 mt-1.5 flex list-none flex-col gap-1 p-0">
        <li :for={problem <- @shown} class="text-[12px] leading-[1.5] font-semibold text-[#5c2f3b]">
          <.to problem={problem} />
        </li>
      </ul>
    </div>
    """
  end

  attr(:problem, :map, required: true)

  defp to(%{problem: %{to: nil}} = assigns), do: ~H"{@problem.words}"

  defp to(assigns) do
    ~H"""
    <button
      type="button"
      phx-click="look"
      phx-value-to={@problem.to}
      phx-value-language={@problem[:language]}
      class="cursor-pointer border-0 bg-transparent p-0 text-start font-bold text-inherit underline decoration-dotted underline-offset-2 hover:decoration-solid max-[640px]:min-h-9 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#5b57d6]"
    >
      {@problem.words}
    </button>
    """
  end

  attr(:state, :map, required: true)

  defp missing(assigns) do
    assigns = assign(assigns, :missing, Held.missing(assigns.state))

    ~H"""
    <div
      class="rounded-[12px] border border-[#ecebe6] bg-[#faf9f6] px-3.5 py-3 text-[12px] leading-[1.5] font-medium text-[#5c5a54]"
      data-testid="commerce-editor-missing"
    >
      <%= if @missing == [] do %>
        <span class="flex items-center gap-2 font-bold text-[#177a53]">
          <UIAdapter.glyph name="check" size={14} stroke="2.4" />{gettext(
            "It has all it needs to be sold."
          )}
        </span>
      <% else %>
        {gettext("Before it can be sold it needs:")}
        <ul class="m-0 mt-1 flex list-none flex-col gap-1 p-0 text-[#4f4bcc]">
          <li :for={one <- @missing}><.to problem={%{words: one.words, to: one.to}} /></li>
        </ul>
      <% end %>
    </div>
    """
  end

  attr(:about, :map, required: true)
  attr(:product, :any, default: nil)
  attr(:myself, :any, required: true)

  defp kept(assigns) do
    ~H"""
    <Components.banner
      tone={:info}
      icon="history"
      title={gettext("You have changes from before that are not saved")}
      testid="commerce-editor-kept"
    >
      {kept_words(@about, @product)}
      <:action>
        <Components.action_button
          variant={:small}
          phx-click="kept_away"
          data-testid="commerce-editor-kept-away"
        >
          {gettext("Throw them away")}
        </Components.action_button>
        <Components.action_button
          variant={:primary}
          phx-click="editor"
          phx-target={@myself}
          phx-value-op="bring_back"
          data-testid="commerce-editor-bring-back"
        >
          {gettext("Bring them back")}
        </Components.action_button>
      </:action>
    </Components.banner>
    """
  end

  defp kept_words(%{kept_version: version}, %{version: now}) when version != now do
    gettext("Somebody saved this product since, so look it over before you save.")
  end

  defp kept_words(_about, _product),
    do: gettext("They were kept for you when you left. Nobody else sees them.")

  attr(:state, :map, required: true)
  attr(:new?, :boolean, required: true)

  defp unsaved(assigns) do
    assigns = assign(assigns, :changed, Held.changed(assigns.state))

    ~H"""
    <div
      class="sticky bottom-4 z-30 flex flex-wrap items-center gap-x-4 gap-y-2.5 rounded-[14px] bg-[#17161a] px-4 py-3 text-white shadow-[0_18px_44px_rgba(30,28,24,0.28)] max-[640px]:bottom-[78px]"
      data-testid="commerce-editor-unsaved"
    >
      <span class="min-w-0 flex-[1_1_240px]">
        <span class="block text-[13px] font-bold">{gettext("You have changes that are not saved")}</span>
        <span :if={@changed != []} class="block text-[11.5px] font-medium text-[#c9c7c1]">
          {gettext("Changed: {$what}.", what: Bidi.listed(@changed))}
        </span>
      </span>
      <button
        type="button"
        phx-click="discard"
        class="h-9 cursor-pointer rounded-[10px] border border-[#4a4850] bg-transparent px-3.5 text-[12.5px] font-bold text-white hover:bg-[#2a2930] max-[640px]:h-11 focus-visible:outline-2 focus-visible:outline-white"
        data-testid="commerce-editor-discard"
      >
        {gettext("Discard")}
      </button>
      <button
        type="submit"
        class="h-9 cursor-pointer rounded-[10px] border-0 bg-[#6d69e6] px-4 text-[12.5px] font-bold text-white hover:brightness-110 max-[640px]:h-11 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-white"
        data-testid="commerce-editor-save-bar"
      >
        {if @new?, do: gettext("Create product"), else: gettext("Save")}
      </button>
    </div>
    """
  end
end
