# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Offers.List do
  @moduledoc """
  What the list of discounts draws and asks (`MishkaCommerce.Offers.Fragments.DiscountList`): its cells, its filters and
  which button a row has. The numbers are of the last 30 days, in the money of the discount, or in US dollars for a master
  over all stores (`MishkaCommerce.Offers.Calculations.MonthInDollars`). A store with no rate keeps its own money there.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Offers.Kinds
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Offers.{Fields, Words}

  @icons %{
    "percent" => "percent",
    "amount" => "coin",
    "buy_x_get_y" => "gift",
    "free_delivery" => "truck"
  }

  @doc "The page of one discount."
  @spec path(map() | String.t()) :: String.t()
  def path(%{id: id}), do: path(id)
  def path(id) when is_binary(id), do: "/admin/dashboard/commerce/discounts/" <> id

  @doc "The icon of what a discount gives."
  @spec icon(String.t()) :: String.t()
  def icon(kind), do: Map.get(@icons, kind, "puzzle")

  ## Cells

  @doc "The name with the code under it."
  @spec name(map()) :: Phoenix.LiveView.Rendered.t()
  def name(discount) do
    assigns = %{
      __changed__: nil,
      name: discount.name,
      icon: icon(discount.kind),
      tone: if(discount.state == :on, do: :info, else: :mute),
      code: discount.code,
      code_words: Words.code(discount),
      many: discount.batch_count || 0
    }

    ~H"""
    <span class="flex min-w-0 items-center gap-3">
      <Components.tile icon={@icon} tone={@tone} size={34} />
      <span class="min-w-0">
        <span class="block truncate text-[13px] font-bold text-[#17161a]"><bdi>{@name}</bdi></span>
        <span class={[
          "block truncate text-[11.5px] font-semibold text-[#5c5a54]",
          @code && Components.mono_font()
        ]}>
          <bdi>{@code_words}</bdi>
        </span>
        <span
          :if={@many > 0}
          class="block truncate text-[11px] font-medium text-[#6f6d68] max-[980px]:whitespace-normal"
        >
          {many(@many)}
        </span>
      </span>
    </span>
    """
  end

  defp many(count) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{+ {$count} single code}}
      *   {{+ {$count} single codes}}\
      """,
      count: count
    )
  end

  @doc "What it gives, its rules and who it is for."
  @spec gives(map()) :: Phoenix.LiveView.Rendered.t()
  def gives(discount) do
    assigns = %{
      __changed__: nil,
      gives: Kinds.gives(discount),
      rules: Words.rules(discount),
      only_for: only_for(discount),
      gone: Words.gone(discount)
    }

    ~H"""
    <span class="block text-[12.5px] font-bold text-[#17161a]">{@gives}</span>
    <span :if={@rules != ""} class="block text-[11px] font-medium text-[#6f6d68]">{@rules}</span>
    <span :if={@only_for} class="block text-[11px] font-semibold text-[#4f4bcc]">
      <bdi>{@only_for}</bdi>
    </span>
    <span :if={@gone} class="block text-[11px] font-semibold text-[#a23a52]">{@gone}</span>
    """
  end

  @doc "Who a discount is only for, or nil."
  @spec only_for(map()) :: String.t() | nil
  def only_for(%{segment_name: name}) when is_binary(name),
    do: gettext("Only for: {$segment}", segment: name)

  def only_for(_everybody_or_gone), do: nil

  @doc "How often it was used, of how many, and when it runs."
  @spec used(map()) :: Phoenix.LiveView.Rendered.t()
  def used(%{uses_count: uses, limit_total: limit} = discount) do
    assigns = %{
      __changed__: nil,
      uses: uses,
      limit: limit,
      words: used_words(uses, limit),
      full?: is_integer(limit) and uses >= limit,
      runs: Words.runs(discount)
    }

    ~H"""
    <span class="block text-[12.5px] font-bold text-[#17161a]">{@words}</span>
    <Components.meter
      :if={@limit}
      value={@uses}
      max={@limit}
      label={gettext("Uses")}
      shown={@words}
      tone={(@full? && :bad) || :info}
      class="my-1 h-1.5 w-full max-w-[120px]"
    />
    <span class="block text-[11px] font-medium text-[#6f6d68]">{@runs}</span>
    """
  end

  @doc "How often it was used: 3 times, or 3 of 500 when it has a limit."
  @spec used_words(non_neg_integer(), pos_integer() | nil) :: String.t()
  def used_words(uses, nil) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} time}}
      *   {{{$count} times}}\
      """,
      count: uses
    )
  end

  def used_words(uses, limit),
    do:
      gettext("{$count} of {$limit}",
        count: uses,
        limit: limit
      )

  @doc "What the orders that used it came to."
  @spec sales(map()) :: Phoenix.LiveView.Rendered.t()
  def sales(discount) do
    case month(discount) do
      {sales, _given, :rated} -> amount(sales, nil)
      {sales, _given, :no_rate} -> amount(sales, no_rate(sales))
    end
  end

  @doc "What buyers did not pay because of it, and how many times that came in as sales."
  @spec given(map()) :: Phoenix.LiveView.Rendered.t()
  def given(discount) do
    {sales, given, _rated} = month(discount)
    amount(given, back(sales, given))
  end

  defp month(%{month_in_dollars: %{sales: sales, given: given}}),
    do: {sales, given, :rated}

  defp month(%{month_in_dollars: :no_rate} = discount),
    do: {discount.month_sales, discount.month_given, :no_rate}

  defp month(%{month_sales: sales, month_given: given}), do: {sales, given, :rated}

  defp no_rate(sales), do: if(some?(sales), do: gettext("no rate to USD"))

  defp some?(nil), do: false
  defp some?(amount), do: Money.positive?(amount)

  @doc "\"×6.4 back\": the sales for each 1 given away, or nil."
  @spec back(Money.t() | nil, Money.t() | nil) :: String.t() | nil
  def back(sales, given) do
    if some?(sales) and some?(given),
      do: gettext("×{$times} back", times: times(sales, given))
  end

  @doc "The sales for each 1 given away, with one decimal."
  @spec times(Money.t(), Money.t()) :: String.t()
  def times(%Money{currency: currency} = sales, %Money{currency: currency} = given) do
    sales.amount
    |> Decimal.div(given.amount)
    |> Decimal.round(1)
    |> Decimal.to_float()
    |> Localized.number()
  end

  defp amount(amount, note) do
    assigns = %{
      __changed__: nil,
      money: if(some?(amount), do: Amount.words(amount)),
      note: note
    }

    ~H"""
    <span class={[
      "block text-[13px] font-semibold",
      Components.space_font(),
      (@money && "text-[#17161a]") || "text-[#8a877f]"
    ]}>
      {@money || "–"}
    </span>
    <span :if={@note} class="block text-[11px] font-medium text-[#6f6d68]">{@note}</span>
    """
  end

  ## Filters

  @doc "The tabs of the list, beside All."
  @spec state_options() :: [{String.t(), String.t()}]
  def state_options do
    [
      {gettext("Running"), "on"},
      {gettext("Paused"), "off"},
      {gettext("Scheduled"), "scheduled"},
      {gettext("Ended"), "ended"},
      {gettext("Drafts"), "draft"},
      {gettext("Give nothing"), "idle"}
    ]
  end

  @doc "One tab. A discount that is used up has ended as well."
  @spec by_state(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def by_state(query, "on", _state), do: Ash.Query.filter(query, state == :on)
  def by_state(query, "off", _state), do: Ash.Query.filter(query, state == :off)
  def by_state(query, "scheduled", _state), do: Ash.Query.filter(query, state == :scheduled)
  def by_state(query, "ended", _state), do: Ash.Query.filter(query, state in [:ended, :used_up])
  def by_state(query, "draft", _state), do: Ash.Query.filter(query, state == :draft)
  def by_state(query, "idle", _state), do: Ash.Query.filter(query, state == :idle)
  def by_state(query, _all, _state), do: query

  @doc "The ways a buyer gets one."
  @spec how_options() :: [{String.t(), String.t()}]
  def how_options do
    [
      {gettext("With a code"), "code"},
      {gettext("Automatic"), "automatic"},
      {gettext("With many single codes"), "many"}
    ]
  end

  @spec by_how(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def by_how(query, "code", _state), do: Ash.Query.filter(query, not automatic)
  def by_how(query, "automatic", _state), do: Ash.Query.filter(query, automatic)
  def by_how(query, "many", _state), do: Ash.Query.filter(query, has_many_codes)
  def by_how(query, _any, _state), do: query

  @spec kind_options() :: [{String.t(), String.t()}]
  def kind_options, do: Fields.built_in()

  @spec by_kind(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def by_kind(query, kind, _state) when is_binary(kind) and kind != "",
    do: Ash.Query.filter(query, kind == ^kind)

  def by_kind(query, _any, _state), do: query

  @doc "How many the list holds with the filters as they are, beside the filters."
  @spec found(non_neg_integer()) :: String.t()
  def found(count) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} discount}}
      *   {{{$count} discounts}}\
      """,
      count: count
    )
  end

  @doc "The orders the list can be put in, beside its own: the running first, the drafts last."
  @spec order_options() :: [{String.t(), String.t()}]
  def order_options do
    [
      {gettext("Newest first"), "newest"},
      {gettext("Name, A to Z"), "name"},
      {gettext("Most used first"), "used"}
    ]
  end

  @doc "Puts the list in one of `order_options/0`."
  @spec ordered(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def ordered(query, "newest", _state), do: first(query, inserted_at: :desc)
  def ordered(query, "name", _state), do: first(query, name: :asc)
  def ordered(query, "used", _state), do: first(query, uses_count: :desc)
  def ordered(query, _running, _state), do: query

  defp first(query, order), do: Ash.Query.sort(query, order, prepend?: true)

  ## Buttons

  @doc "Whether all it was for is deleted, so the row has a way to mend it."
  @spec gone?(map(), map()) :: boolean()
  def gone?(discount, _table), do: is_binary(Words.gone(discount))

  @spec has_code?(map(), map()) :: boolean()
  def has_code?(%{code: code}, _state), do: is_binary(code)

  @spec runs?(map(), map()) :: boolean()
  def runs?(%{state: state}, _table), do: state == :on

  @spec paused?(map(), map()) :: boolean()
  def paused?(%{state: state}, _table), do: state == :off

  @spec waits?(map(), map()) :: boolean()
  def waits?(%{state: state, status: status}, _table),
    do: state == :draft or (state == :scheduled and status == :on)

  ## Words

  @spec more() :: String.t()
  def more, do: gettext("Show more")

  @spec empty_text() :: String.t()
  def empty_text,
    do: gettext("Make a code a buyer types, or an offer that counts by itself.")
end
