# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.CollectionPanels do
  @moduledoc """
  The cards of the page One collection, each given the collection as `CollectionMoves.find/2` reads it. A press sends the page
  `match`, `drop_rule`, `sort`, `switch` or `copied`.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCommerce.Catalogue.CollectionFields
  alias MishkaCommerce.Catalogue.Helpers.CollectionWords
  alias MishkaCommerce.Conditions
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Parts.Catalogue.{CollectionCards, CollectionRows, ProductRow}
  alias MishkaCommerceWeb.Shared.FormWindow
  alias Phoenix.LiveView.JS

  ## The wide side

  @doc "The rules of one that fills itself, and how many products fit each. `fits` is `Collections.fits/1`, nil until it is counted."
  attr(:collection, :map, required: true)
  attr(:fits, :map, default: nil)
  attr(:window, :string, required: true, doc: "the id of the window that adds a rule")

  @spec rules(map()) :: Phoenix.LiveView.Rendered.t()
  def rules(assigns) do
    assigns = assign(assigns, :rows, rule_rows(assigns.collection, assigns.fits))

    ~H"""
    <Components.card
      title={gettext("Rules")}
      sub={fits_words(@fits)}
      icon="bolt"
      tone={:blue}
      testid="commerce-collection-rules"
    >
      <:tools>
        <Components.segmented
          :if={length(@rows) > 1}
          options={[
            %{value: "all", label: gettext("Fits every rule")},
            %{value: "any", label: gettext("Fits one of them")}
          ]}
          value={@collection.match}
          event="match"
          label={gettext("How the rules count together")}
          testid="commerce-collection-match"
        />
      </:tools>
      <ul class="m-0 flex list-none flex-col gap-1.5 p-0">
        <li
          :for={row <- @rows}
          class="flex items-center gap-3 rounded-[10px] bg-[#faf9f6] py-1.5 ps-3 pe-2"
          data-testid="commerce-collection-rule"
        >
          <span class="min-w-0 flex-1 text-[12.5px] font-bold text-[#17161a] [overflow-wrap:anywhere]">
            <bdi>{row.words}</bdi>
          </span>
          <Components.chip :if={match?({:on, _label}, row.plugin)} plugin>
            {elem(row.plugin, 1)}
          </Components.chip>
          <span class={["flex-none text-[11.5px] font-bold", Design.tone(row.tone).fg]}>
            {row.note}
          </span>
          <button
            type="button"
            phx-click="drop_rule"
            phx-value-rule={row.rule}
            aria-label={gettext("Remove the rule {$rule}", rule: row.words)}
            title={gettext("Remove the rule {$rule}", rule: row.words)}
            class="mk-b2 inline-flex size-[26px] flex-none cursor-pointer items-center justify-center rounded-lg border border-[#ecebe6] bg-white text-[#5c5a54] max-[640px]:size-11"
            data-testid="commerce-collection-rule-drop"
          >
            <Components.glyph name="x" size={12} />
          </button>
        </li>
      </ul>
      <Components.action_button
        class="mt-3"
        variant={:small}
        icon="plus"
        phx-click={FormWindow.open(@window)}
        aria-haspopup="dialog"
        data-testid="commerce-collection-rule-add"
      >
        {gettext("Add a rule")}
      </Components.action_button>
    </Components.card>
    """
  end

  defp rule_rows(%{rules: rules, site_id: site_id}, fits) do
    fields = CollectionFields.all(site_id)

    for {rule, count} <- Enum.zip(rules, each(fits, rules)) do
      plugin = CollectionFields.plugin(rule, site_id)
      {tone, note} = stands(plugin, count)

      %{
        rule: JSON.encode!(rule),
        words: Conditions.words(rule, fields),
        plugin: plugin,
        tone: tone,
        note: note
      }
    end
  end

  defp each(%{each: each}, rules) when length(each) == length(rules), do: each
  defp each(_not_counted_yet, rules), do: Enum.map(rules, fn _rule -> nil end)

  defp stands({:off, label}, _count), do: {:bad, CollectionCards.off(label)}
  defp stands(_on, nil), do: {:mute, "…"}
  defp stands(_on, {:exact, 0}), do: {:warn, gettext("none fits")}

  defp stands(_on, {:at_least, count}), do: {:mute, gettext("{$count}+ fit", count: count)}

  defp stands(_on, {:exact, count}),
    do:
      {:mute,
       gettext(
         ".input {$count :number}\n.match $count\none {{{$count} fits}}\n* {{{$count} fit}}",
         count: count
       )}

  defp fits_words(nil), do: gettext("Only live products are checked.")

  defp fits_words(%{all: all, live: live}) do
    gettext(
      """
      .input {$live :number}
      .match $live
      one {{It fits {$all} of the {$live} live product of the store. Only live products are checked.}}
      *   {{It fits {$all} of the {$live} live products of the store. Only live products are checked.}}\
      """,
      all: CollectionCards.number(all),
      live: live
    )
  end

  @doc "The live products that miss one rule alone, each with the rule. Nothing while there is none."
  attr(:collection, :map, required: true)
  attr(:outside, :list, required: true, doc: "`Collections.just_outside/1`")

  @spec outside(map()) :: Phoenix.LiveView.Rendered.t()
  def outside(assigns) do
    assigns = assign(assigns, :fields, CollectionFields.all(assigns.collection.site_id))

    ~H"""
    <Components.card
      :if={@outside != []}
      title={gettext("Just outside")}
      sub={gettext("Live products that miss one rule and fit all the others.")}
      icon="search"
      tone={:mute}
      testid="commerce-collection-outside"
    >
      <ul class="m-0 flex list-none flex-col p-0">
        <li
          :for={{product, rule} <- @outside}
          class="relative flex items-center gap-2.5 border-b border-[#f0efea] py-2 last:border-b-0 hover:bg-[#fcfbf9]"
        >
          <Components.swatch look={ProductRow.look(product)} size={30} />
          <span class="min-w-0 flex-1">
            <.link
              navigate={CollectionRows.path(product)}
              class="block truncate text-[12.5px] font-bold text-[#17161a] no-underline after:absolute after:inset-0"
            >
              <bdi>{ProductRow.name(product)}</bdi>
            </.link>
            <span class="block text-[11.5px] font-medium text-[#6f6d68]">
              {gettext("misses: {$rule}", rule: Conditions.words(rule, @fields))}
            </span>
          </span>
          <span class={["text-xs font-semibold whitespace-nowrap", Components.space_font()]}>
            {ProductRow.price_words(product)}
          </span>
        </li>
      </ul>
    </Components.card>
    """
  end

  @doc "The orders its products can stand in, with the one it has pressed."
  attr(:collection, :map, required: true)

  @spec sort(map()) :: Phoenix.LiveView.Rendered.t()
  def sort(assigns) do
    ~H"""
    <Components.segmented
      options={sorts(@collection)}
      value={@collection.sort}
      event="sort"
      label={gettext("The order on the site")}
      testid="commerce-collection-sort"
    />
    """
  end

  defp sorts(%{kind: :hand} = collection),
    do: [%{value: :by_hand, label: gettext("By hand")} | sorts(%{collection | kind: :rule})]

  defp sorts(_by_rule) do
    [
      %{value: :best, label: gettext("Best selling")},
      %{value: :newest, label: gettext("Newest")},
      %{value: :price_up, label: gettext("Lowest price")},
      %{value: :price_down, label: gettext("Highest price")},
      %{value: :name, label: gettext("Name")}
    ]
  end

  @doc "How the list of its products is filled and put in order, in a sentence."
  @spec order_words(map()) :: String.t()
  def order_words(%{kind: :rule}) do
    gettext("Filled by the rules. To take a product out, change the rules or the product.")
  end

  def order_words(%{sort: :by_hand}),
    do: gettext("In the order of the site. The arrows move a product, the cross takes it out.")

  def order_words(_sorted),
    do: gettext("Sorted for you. Pick \"By hand\" to order them yourself.")

  @doc "What is in it and what the site shows of it, under the list: `holds` is `%{count:, shown:}`, nil until it is counted."
  @spec foot(map(), map() | nil) :: String.t()
  def foot(_collection, nil), do: "…"

  def foot(%{hidden: true}, %{count: count}) do
    gettext("{$products}. It is hidden, so the site shows none of them.",
      products: CollectionCards.products(count)
    )
  end

  def foot(collection, %{count: count, shown: shown}) do
    words =
      gettext("{$products}, {$shown} shown on the site.",
        products: CollectionCards.products(count),
        shown: CollectionCards.number(shown)
      )

    if collection.kind == :hand and collection.drafts_count > 0,
      do: words <> " " <> gettext("A draft waits here and shows once it is live."),
      else: words
  end

  @doc "What stands in place of the list while nothing is in it: its title and what to do."
  @spec none(map()) :: %{title: String.t(), text: String.t()}
  def none(%{kind: :rule}) do
    %{
      title: gettext("No product fits the rules"),
      text: gettext("Change a rule, or wait: the list fills by itself as soon as a product fits.")
    }
  end

  def none(_by_hand) do
    %{
      title: gettext("No product yet"),
      text: gettext("Add the first ones. The page of the site is empty until then.")
    }
  end

  ## The narrow side

  @doc "Its address and the three switches of where it is shown."
  attr(:collection, :map, required: true)

  @spec site(map()) :: Phoenix.LiveView.Rendered.t()
  def site(assigns) do
    assigns =
      assign(assigns,
        address: CollectionCards.address(assigns.collection),
        host: host(assigns.collection)
      )

    ~H"""
    <Components.card title={gettext("On the site")} icon="globe" testid="commerce-collection-site">
      <div class="flex items-center gap-2 rounded-[10px] border border-[#ecebe6] bg-[#faf9f6] py-1.5 ps-3 pe-1.5">
        <span
          dir="ltr"
          class={[
            "min-w-0 flex-1 truncate text-[11.5px] font-semibold text-[#3a382f]",
            Components.mono_font()
          ]}
          data-testid="commerce-collection-address"
        >
          {@address || gettext("none yet")}
        </span>
        <Components.action_button
          :if={@address}
          variant={:small}
          icon="copy"
          phx-click={"mishka:copy" |> JS.dispatch(detail: %{text: @address}) |> JS.push("copied")}
          data-testid="commerce-collection-address-copy"
        >
          {gettext("Copy")}
        </Components.action_button>
      </div>
      <p
        :if={@collection.hidden}
        class="mt-2 mb-0 text-[11.5px] font-medium text-[#8a5a00]"
        data-testid="commerce-collection-address-shut"
      >
        {gettext("It is hidden: a visitor does not find this address until you show it.")}
      </p>
      <Components.toggle_row
        :for={switch <- switches(@collection, @host)}
        first
        on={switch.on}
        title={switch.title}
        help={switch.help}
        phx-click="switch"
        phx-value-switch={switch.key}
        phx-value-on={to_string(!switch.on)}
        testid={"commerce-collection-#{switch.key}"}
      />
    </Components.card>
    """
  end

  defp host(%{site_id: site_id}) do
    case SiteState.get(site_id) do
      {:ok, %{host: host}} -> host
      {:error, :not_found} -> gettext("the site")
    end
  end

  defp switches(collection, host) do
    [
      %{
        key: "in_menu",
        on: collection.in_menu,
        title: gettext("Show in the menu"),
        help: gettext("An entry in the menu of {$site}.", site: host)
      },
      %{
        key: "on_home",
        on: collection.on_home,
        title: gettext("Show on the home page"),
        help: gettext("A row of its first products, where the home page lists collections.")
      },
      %{
        key: "hidden",
        on: collection.hidden,
        title: gettext("Hidden"),
        help: gettext("No page, no menu entry. The collection waits in the admin.")
      }
    ]
  end

  @doc "Its name in each language of the store."
  attr(:collection, :map, required: true)
  attr(:window, :string, required: true, doc: "the id of the window that changes them")

  @spec names(map()) :: Phoenix.LiveView.Rendered.t()
  def names(assigns) do
    assigns = assign(assigns, :names, in_languages(assigns.collection))

    ~H"""
    <Components.card title={gettext("Names")} icon="edit" testid="commerce-collection-names">
      <:tools>
        <Components.action_button
          variant={:small}
          phx-click={FormWindow.open(@window, record_id: @collection.id)}
          aria-haspopup="dialog"
          data-testid="commerce-collection-names-edit"
        >
          {gettext("Edit")}
        </Components.action_button>
      </:tools>
      <dl class="m-0 flex flex-col">
        <div
          :for={{language, name} <- @names}
          class="flex items-baseline justify-between gap-3 border-b border-[#f0efea] py-2 last:border-b-0"
        >
          <dt class="text-[12px] font-medium text-[#6f6d68]">{language}</dt>
          <dd class={[
            "m-0 min-w-0 text-end text-[12.5px] font-bold [overflow-wrap:anywhere]",
            (name && "text-[#17161a]") || "text-[#8a5a00]"
          ]}>
            <bdi>{name || gettext("No name yet")}</bdi>
          </dd>
        </div>
      </dl>
    </Components.card>
    """
  end

  defp in_languages(%{site_id: site_id, name: name} = collection) do
    [main | others] = Languages.site(site_id)

    [
      {Languages.name(main), name}
      | Enum.map(others, &{Languages.name(&1), CollectionWords.name(collection, &1)})
    ]
  end
end
