# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Stock.List do
  @moduledoc """
  What the list of the Stock page draws, asks and counts (`MishkaCommerce.Stock.Fragments.ShelfTable`).

  The page hears `{:stock_counted, groups, count}` once a count is saved: `groups` is `{site_id, group_id}` of
  each store counted, which an undo names.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.{Settings, Stock}
  alias MishkaCommerce.Stock.Preparations.ShelfList
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.FieldTypes.Whole
  alias MishkaCommerceWeb.Parts.Stock.Words
  alias MishkaCommerceWeb.Shared.Refusal
  alias Phoenix.LiveView.JS

  @stock ["admin:dashboard:commerce:stock"]
  @counted %{min: 0, max: 99_999}

  @doc "Whether `user` changes the stock, or only looks at it."
  @spec keeper?(map() | nil) :: boolean()
  def keeper?(nil), do: false
  def keeper?(user), do: AccessPermissions.match?(user, %{}, permissions: @stock)

  @doc "Whether the reader may change the units of this variant: a set has none of its own."
  @spec changes?(map() | nil, map()) :: boolean()
  def changes?(%{is_set: true}, _state), do: false
  def changes?(_record, %{current_user: user}), do: keeper?(user)

  ## Cells

  @doc "The variant: its product, its options, its SKU, and what is special about it."
  @spec variant(map()) :: Phoenix.LiveView.Rendered.t()
  def variant(record) do
    assigns = %{
      __changed__: nil,
      name: Words.product(record),
      options: Words.options(record),
      sku: record.sku,
      tags: tags(record),
      draft?: record.draft
    }

    ~H"""
    <span class={["flex min-w-0 items-center gap-[11px]", @draft? && "opacity-75"]}>
      <Components.swatch icon="box" size={34} />
      <span class="min-w-0">
        <span class="block truncate text-[12.5px] font-bold text-[#17161a]"><bdi>{@name}</bdi></span>
        <span class="flex flex-wrap gap-x-[7px] text-[11px] font-medium text-[#6f6d68]">
          <span :if={@options} class="min-w-0 truncate"><bdi>{@options}</bdi></span>
          <span class={["flex-none text-[10.5px]", Components.mono_font()]}>{@sku}</span>
          <span
            :for={{words, class, title} <- @tags}
            title={title}
            class={["flex-none font-bold", class]}
          >
            {words}
          </span>
        </span>
      </span>
    </span>
    """
  end

  defp tags(record) do
    [
      record.draft && {gettext("draft"), "text-[#8a5a00]", nil},
      (record.all_gone and Settings.get("commerce.stock.hide_sold_out", record.site_id)) &&
        {gettext("off the site: sold out"), "text-[#5c5a54]", nil},
      record.is_set &&
        {gettext("a set"), "text-[#4f4bcc]",
         gettext("It can sell what its parts allow, and an order takes the parts off the shelf.")},
      record.waiting > 0 && {Words.waits(record.waiting), "text-[#4f4bcc]", nil}
    ]
    |> Enum.filter(& &1)
  end

  @doc "What a buyer can order now, and the state it is in."
  @spec to_sell(map()) :: Phoenix.LiveView.Rendered.t()
  def to_sell(%{to_sell: units, state: state, live: live?}) do
    assigns = %{__changed__: nil, units: units || 0, state: state, live?: live?}

    ~H"""
    <span class="flex items-center gap-2">
      <span class={["min-w-[26px] text-sm font-semibold text-[#17161a]", Components.space_font()]}>
        {Localized.number(@units)}
      </span>
      <Components.state_pill kind={:stock} state={@state} class={!@live? && "opacity-60 grayscale"} />
    </span>
    """
  end

  @doc "The units open orders hold."
  @spec held(map()) :: Phoenix.LiveView.Rendered.t()
  def held(%{held: units}), do: number(units, Localized.number(units), "text-[#17161a]")

  @doc "The units that are there, held ones too. A set has its parts."
  @spec on_shelf(map()) :: Phoenix.LiveView.Rendered.t()
  def on_shelf(%{is_set: true}), do: number(1, gettext("its parts"), "text-[#6f6d68]")
  def on_shelf(%{on_shelf: units}), do: number(1, Localized.number(units), "text-[#17161a]")

  @doc "The units of batches on their way."
  @spec coming(map()) :: Phoenix.LiveView.Rendered.t()
  def coming(%{coming: 0}), do: number(0, "0", "")

  def coming(%{coming: units}),
    do: number(units, "+" <> Localized.number(units), "text-[#177a53]")

  defp number(units, words, class) do
    assigns = %{
      __changed__: nil,
      words: words,
      class: if(units == 0, do: "text-[#a8a5a0]", else: class)
    }

    ~H"""
    <span class={["text-[12.5px] font-semibold", @class]}>{@words}</span>
    """
  end

  @doc "The number it is low from: a button for who keeps the stock."
  @spec low_from(map(), map()) :: Phoenix.LiveView.Rendered.t()
  def low_from(%{id: id, low_from: low_from}, %{current_user: user}) do
    assigns = %{__changed__: nil, id: id, low_from: low_from, keeper?: keeper?(user)}

    ~H"""
    <button
      :if={@keeper?}
      type="button"
      phx-click={JS.push("stock_low", value: %{id: @id})}
      aria-haspopup="dialog"
      title={gettext("Change the number from which this variant counts as low")}
      class="mk-b2 relative z-[1] h-[26px] min-w-[34px] cursor-pointer rounded-lg border border-[#ecebe6] bg-white px-2 text-xs font-bold text-[#3a382f] max-[640px]:h-11 max-[640px]:min-w-11"
      data-testid="commerce-stock-low"
    >
      {Localized.number(@low_from)}
    </button>
    <span :if={!@keeper?} class="text-xs font-semibold text-[#3a382f]">
      {Localized.number(@low_from)}
    </span>
    """
  end

  @doc "How long what is left lasts, or whether more is coming."
  @spec lasts(map()) :: Phoenix.LiveView.Rendered.t()
  def lasts(record) do
    {words, class} = Words.lasts(record)
    assigns = %{__changed__: nil, words: words, class: class}

    ~H"""
    <span class={["block truncate text-xs font-semibold", @class]}>{@words}</span>
    """
  end

  ## Filters

  @doc "The tabs, beside the one of every variant."
  @spec tabs() :: [{String.t(), String.t()}]
  def tabs do
    [
      {gettext("Sold out"), "sold_out"},
      {gettext("Low"), "low"},
      {gettext("Held by orders"), "held"},
      {gettext("On its way"), "coming"}
    ]
  end

  @doc "The rows of a tab."
  @spec by_tab(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def by_tab(query, "sold_out", _state), do: ShelfList.tab(query, :sold_out)
  def by_tab(query, "low", _state), do: ShelfList.tab(query, :low)
  def by_tab(query, "held", _state), do: ShelfList.tab(query, :held)
  def by_tab(query, "coming", _state), do: ShelfList.tab(query, :coming)
  def by_tab(query, _every, _state), do: query

  @doc "What the ready views narrow the list to."
  @spec marks() :: [{String.t(), String.t()}]
  def marks do
    [
      {gettext("Nothing on its way"), "reorder"},
      {gettext("Buyers wait for it"), "waiting"}
    ]
  end

  @doc "The rows of a mark."
  @spec by_mark(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def by_mark(query, "reorder", _state), do: ShelfList.mark(query, :reorder)
  def by_mark(query, "waiting", _state), do: ShelfList.mark(query, :waiting)
  def by_mark(query, _none, _state), do: query

  @doc "The search: a product, an option or a SKU that holds the text."
  @spec search(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def search(query, text, _state) when is_binary(text),
    do: ShelfList.text(query, text |> String.trim() |> String.slice(0, 200))

  def search(query, _none, _state), do: query

  @doc "The orders beside the list's own."
  @spec order_options() :: [{String.t(), String.t()}]
  def order_options do
    [
      {gettext("Product, A to Z"), "name"},
      {gettext("Most to sell first"), "most"},
      {gettext("Runs out soonest"), "soonest"}
    ]
  end

  @doc "Puts the list in one of `order_options/0`."
  @spec ordered(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def ordered(query, "name", _state), do: first(query, name: :asc, position: :asc)
  def ordered(query, "most", _state), do: first(query, to_sell: :desc)
  def ordered(query, "soonest", _state), do: first(query, lasts: :asc_nils_last)
  def ordered(query, _need, _state), do: query

  defp first(query, order), do: Ash.Query.sort(query, order, prepend?: true)

  ## Counting

  @doc "The cell a counted number is typed in. A set has none."
  @spec count_cell(map(), map()) :: map() | nil
  def count_cell(%{is_set: true}, _state), do: nil

  def count_cell(%{to_sell: units} = shelf, _state),
    do: %{
      type: :number,
      value: to_string(units),
      min: 0,
      step: 1,
      note: shelf |> Words.set_aside() |> count_note()
    }

  defp count_note(0), do: nil

  defp count_note(held),
    do: gettext("{$count} more held by orders", count: Localized.number(held))

  @doc "The head of the count's bar."
  @spec count_title() :: String.t()
  def count_title, do: gettext("Counting the shelf")

  @doc "The button of the count's bar."
  @spec count_save() :: String.t()
  def count_save, do: gettext("Save the count")

  @doc "Whether a counted number is a whole one from 0 to 99,999, with the words of why not."
  @spec check_count(map(), map()) :: %{String.t() => String.t()}
  def check_count(%{changes: %{"to_sell" => typed}}, _state),
    do: if(whole(typed), do: %{}, else: %{"to_sell" => Whole.sentence(@counted)})

  @doc """
  Saves a count, all of a store or none of it. A number that is not a whole one from 0 to 99,999 stops the
  whole count, and a variant that sold since its number was read stops its store's: it is the first step of the
  error's path.
  """
  @spec save_count([map()], map()) :: %{String.t() => %{String.t() => String.t()}}
  def save_count(edits, %{current_user: user}) do
    counted = Enum.map(edits, &counted/1)

    case Enum.filter(counted, &is_nil(&1.units)) do
      [] -> counted |> Enum.group_by(& &1.site_id) |> Enum.map(&store(&1, user)) |> told()
      wrong -> refused(counted, Enum.map(wrong, & &1.id), Whole.sentence(@counted))
    end
  end

  defp counted(%{record: %{id: id, site_id: site_id}, changes: %{"to_sell" => typed}} = edit),
    do: %{id: id, site_id: site_id, units: whole(typed), seen: whole(edit.seen["to_sell"])}

  defp whole(typed) do
    case Whole.read(typed, @counted) do
      {:ok, units} -> units
      {:error, _sentence} -> nil
    end
  end

  defp store({site_id, rows}, user) do
    case Stock.count(rows, Reader.acting(user, site_id)) do
      {:ok, group_id} -> {:ok, {site_id, group_id}, length(rows)}
      {:error, error} -> {:error, refused(rows, about(error), Refusal.sentence(error))}
    end
  end

  defp about(%{errors: errors}) when is_list(errors),
    do: for(%{path: [id | _more]} <- errors, is_binary(id), do: id)

  defp refused(rows, wrong, sentence) do
    wrong = if wrong == [], do: Enum.map(rows, & &1.id), else: wrong

    Map.new(rows, fn %{id: id} ->
      words =
        if id in wrong, do: sentence, else: gettext("Not saved yet: another number is wrong")

      {id, %{"to_sell" => words}}
    end)
  end

  defp told(answers) do
    saved = for {:ok, group, rows} <- answers, do: {group, rows}

    if saved != [] do
      {groups, rows} = Enum.unzip(saved)
      send(self(), {:stock_counted, groups, Enum.sum(rows)})
    end

    for {:error, refused} <- answers, reduce: %{}, do: (all -> Map.merge(all, refused))
  end

  ## Words

  @doc "The button that reads the next rows."
  @spec more() :: String.t()
  def more, do: gettext("Show more variants")

  @doc "Under the words of an empty list."
  @spec empty_text() :: String.t()
  def empty_text,
    do:
      gettext("Every variant of a product whose stock is counted is here as soon as you add one.")
end
