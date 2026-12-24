# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Frame do
  @moduledoc """
  What the cards of the Overview share: the head of a card, its short error with "Try again" when its read failed, its words while
  there is nothing to show, and how amounts and changes are written.

  A card is a module with `load/3`, which reads its numbers through `read/3`, and `render/1`, which draws them in a `card/1`. The
  board (`MishkaCmsCore.Dashboard.Board`) loads each on its own, so a slow or a broken one never holds the others.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.{Localized, Settings}
  alias MishkaCommerce.{Amount, Failure, Numbers}
  alias MishkaCommerceWeb.{Components, Design}
  alias Phoenix.LiveView.JS

  @doc "What `function` of `module` reads, or `:failed` when it raises. The reason goes to the log alone."
  @spec read(module(), atom(), [term()]) :: term() | :failed
  def read(module, function, arguments) do
    case Failure.guarded(module, function, arguments) do
      {:ok, data} -> data
      :error -> :failed
    end
  end

  attr(:widget, :map, required: true)
  attr(:data, :any, required: true)
  attr(:icon, :string, required: true)
  attr(:tone, :atom, default: :info)
  attr(:sub, :any, default: nil)
  attr(:pill, :map, default: nil)
  attr(:more, :string, default: nil, doc: "the words of the link at the foot")
  attr(:to, :string, default: nil, doc: "where that link leads")

  attr(:empty, :string,
    default: nil,
    doc: "what the card says instead of its content, while it has none"
  )

  slot(:tools)
  slot(:inner_block, required: true)

  @doc "A card: its head, and its content, its words for nothing, or its error."
  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div class="flex min-w-0 flex-col" data-testid={testid(@widget)}>
      <Components.card_head
        title={Settings.text(@widget.title)}
        icon={@icon}
        tone={@tone}
        sub={@data != :failed && @sub}
        pill={if(@data != :failed, do: @pill)}
        class="mb-4"
      >
        {if @data != :failed, do: render_slot(@tools)}
      </Components.card_head>
      <.failed :if={@data == :failed} widget={@widget} />
      <p
        :if={@data != :failed and @empty}
        class="m-0 rounded-xl bg-[#faf9f6] px-4 py-5 text-center text-[12.5px] font-medium text-[#6f6d68]"
        data-testid={testid(@widget) <> "-empty"}
      >
        {@empty}
      </p>
      {if @data != :failed and !@empty, do: render_slot(@inner_block)}
      <div :if={(@data != :failed and @more) && @to} class="mt-4 flex justify-end">
        <.link
          navigate={@to}
          class="text-xs font-extrabold text-[#4f4bcc] no-underline hover:underline max-[640px]:py-3"
          data-testid={testid(@widget) <> "-more"}
        >
          {@more}
        </.link>
      </div>
    </div>
    """
  end

  attr(:widget, :map, required: true)

  @doc "The error of one card, whose button reads that card again."
  @spec failed(map()) :: Phoenix.LiveView.Rendered.t()
  def failed(assigns) do
    ~H"""
    <Components.list_state
      state={:error}
      title={gettext("This card could not be read")}
      text={gettext("The rest of the page is still correct.")}
      retry={JS.push("commerce_card_again", value: %{id: @widget.id})}
      testid={testid(@widget)}
    />
    """
  end

  @doc "The name of a card in the page, for a test: `commerce-overview-needs`."
  @spec testid(map()) :: String.t()
  def testid(%{id: "commerce_" <> name}), do: "commerce-overview-" <> name
  def testid(%{id: id}), do: "commerce-overview-" <> id

  attr(:amounts, :list,
    required: true,
    doc: "an amount for each currency, which are never added up"
  )

  attr(:class, :any, default: nil)

  @doc "Amounts in several currencies, each on a line of its own and the first the largest."
  @spec amounts(map()) :: Phoenix.LiveView.Rendered.t()
  def amounts(%{amounts: [first | more]} = assigns) do
    assigns = assign(assigns, first: first, others: more)

    ~H"""
    <span class={@class}><Components.money money={@first} /></span>
    <span :for={amount <- @others} class="block text-[12px] font-semibold opacity-80">
      <Components.money money={amount} strong={false} />
    </span>
    """
  end

  def amounts(assigns), do: ~H""

  attr(:now, :any, required: true)
  attr(:before, :any, required: true)
  attr(:less_is_good, :boolean, default: false)
  attr(:dark, :boolean, default: false)

  @doc "By how much a number changed against the days before: an arrow, the percent, and the words for a screen reader."
  @spec change(map()) :: Phoenix.LiveView.Rendered.t()
  def change(assigns) do
    change = Numbers.change(assigns.now, assigns.before)
    assigns = assign(assigns, change: change, tone: tone(change, assigns.less_is_good))

    ~H"""
    <span
      :if={@change}
      class={[
        "inline-flex items-center gap-0.5 text-[11px] font-bold whitespace-nowrap",
        colour(@tone, @dark)
      ]}
    >
      <Components.glyph
        :if={@change != 0}
        name={if(@change > 0, do: "chevu", else: "chevd")}
        size={11}
      />
      <span aria-hidden="true">{percent(abs(@change))}</span>
      <span class="sr-only">{said(@change)}</span>
    </span>
    """
  end

  defp tone(nil, _less), do: :mute
  defp tone(0, _less), do: :mute
  defp tone(change, less_is_good), do: if(change > 0 != less_is_good, do: :ok, else: :bad)

  defp colour(:ok, true), do: "text-[#7fd6ac]"
  defp colour(:bad, true), do: "text-[#f3a5b5]"
  defp colour(_mute, true), do: "text-[#a8a5a0]"
  defp colour(tone, _light), do: Design.tone(tone).fg

  defp said(0), do: gettext("as much as before")

  defp said(change) when change > 0,
    do: gettext("{$percent} more than before", percent: percent(change))

  defp said(change), do: gettext("{$percent} less than before", percent: percent(-change))

  @doc "A whole percent, as the reader writes it."
  @spec percent(integer()) :: String.t()
  def percent(whole), do: Localized.number(whole / 100, format: :percent)

  @doc "How high a bar of `value` is, for a drawing alone: no sum is made of it."
  @spec height(Money.t() | number()) :: float() | integer()
  def height(%Money{amount: amount}), do: Decimal.to_float(amount)
  def height(number), do: number

  @doc "A number of the page in words: an amount, or a count."
  @spec shown(Money.t() | number() | nil) :: String.t()
  def shown(nil), do: gettext("none yet")
  def shown(%Money{} = money), do: Amount.words(money)
  def shown(number), do: Localized.number(number)

  @doc "How many percent `value` is of `top`, for the width of a bar."
  @spec share(Money.t() | number(), Money.t() | number()) :: integer()
  def share(value, top), do: value |> Numbers.percent(top) |> max(0) |> min(100)

  slot(:inner_block, required: true)

  @doc "What a card found in its numbers, in a sentence at its foot."
  @spec note(map()) :: Phoenix.LiveView.Rendered.t()
  def note(assigns) do
    ~H"""
    <p class="mt-4 mb-0 flex items-center gap-2.5 rounded-xl border border-[#ecebe6] bg-[#faf9f6] px-3 py-2.5 text-[12.5px] font-semibold text-[#17161a]">
      <Components.tile icon="spark" tone={:info} size={26} />
      <span class="min-w-0">{render_slot(@inner_block)}</span>
    </p>
    """
  end

  attr(:parts, :list, required: true, doc: "`{colour, percent}` of each part, in their order")

  @doc "The parts of a whole in one band. Its numbers stand in words beside it, so a screen reader is not told of it."
  @spec band(map()) :: Phoenix.LiveView.Rendered.t()
  def band(assigns) do
    ~H"""
    <div aria-hidden="true" class="mb-3.5 flex h-2 gap-0.5 overflow-hidden rounded-full bg-[#f2f1ec]">
      <span
        :for={{colour, percent} <- @parts}
        class="h-full"
        style={"width: #{percent}%; background: #{colour}"}
      ></span>
    </div>
    """
  end

  @doc "The words for the last 30 days, which every card but the chart is of."
  @spec month() :: String.t()
  def month, do: gettext("The last 30 days")
end
