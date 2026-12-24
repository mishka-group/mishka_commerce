# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Returns.ReturnRow do
  @moduledoc "The cells of a return in the list of the page Returns, and the one thing to do with it next. They read what the row has and ask nothing."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Returns.ReturnWords

  @doc "What comes back, the number of its order, and since when."
  @spec pieces(map()) :: Phoenix.LiveView.Rendered.t()
  def pieces(%{lines: lines, about_order: about, asked_at: at, test: test?}) do
    assigns = %{
      __changed__: nil,
      look: Enum.find_value(lines, & &1.look),
      name: ReturnWords.called(lines),
      test?: test?,
      note: Bidi.dotted([about[:number], gettext("asked {$ago}", ago: Localized.ago(at))])
    }

    ~H"""
    <span class="flex min-w-0 items-center gap-2.5">
      <Components.swatch look={@look} size={34} />
      <span class="min-w-0">
        <span class="flex min-w-0 items-center gap-1.5 text-[12.5px] font-bold text-[#17161a]">
          <bdi class="truncate">{@name}</bdi>
          <span :if={@test?} title={gettext("A test order")} class="inline-flex text-[#8a5a00]">
            <Components.glyph name="beaker" size={13} />
            <span class="sr-only">{gettext("A test order")}</span>
          </span>
        </span>
        <span class="block truncate text-[11px] font-medium text-[#6f6d68]">{@note}</span>
      </span>
    </span>
    """
  end

  @doc "Whose it is, and the town."
  @spec buyer(map()) :: Phoenix.LiveView.Rendered.t()
  def buyer(%{about_order: about}),
    do: two(ReturnWords.buyer(about), ReturnWords.town(about))

  @doc "Why it comes back, with the words of the buyer."
  @spec reason(map()) :: Phoenix.LiveView.Rendered.t()
  def reason(%{reason_label: label, words: words}), do: two(ReturnWords.translated(label), words)

  @doc "What the buyer wants for it, and how it comes back."
  @spec wants(map()) :: Phoenix.LiveView.Rendered.t()
  def wants(%{wants: wants, way_back: way}),
    do: two(ReturnWords.wants(wants), ReturnWords.way(way))

  defp two(first, second) do
    assigns = %{__changed__: nil, first: first, second: second}

    ~H"""
    <span class="block truncate text-[12.5px] font-semibold text-[#17161a]"><bdi>{@first}</bdi></span>
    <span :if={@second} class="block truncate text-[11px] font-medium text-[#6f6d68]">
      <bdi>{@second}</bdi>
    </span>
    """
  end

  @doc "What the pieces cost the buyer, or what they got back."
  @spec worth(map()) :: Phoenix.LiveView.Rendered.t()
  def worth(%{items: items, given: given}) do
    assigns = %{__changed__: nil, amount: Amount.words(given || items), given?: given != nil}

    ~H"""
    <span class={["block text-[12.5px] font-semibold text-[#17161a]", Components.space_font()]}>
      {@amount}
    </span>
    <span :if={@given?} class="block text-[11px] font-medium text-[#6f6d68]">
      {gettext("given back")}
    </span>
    """
  end

  @doc "Where it stands."
  @spec state(map()) :: Phoenix.LiveView.Rendered.t()
  def state(return) do
    assigns = %{__changed__: nil, entry: ReturnWords.pill(return), late?: late?(return)}

    ~H"""
    <Components.pill entry={@entry} />
    <span :if={@late?} class="mt-0.5 block text-[11px] font-bold text-[#a23a52]">
      {gettext("asked after the days")}
    </span>
    """
  end

  defp late?(%{state: :asked, late: late?}), do: late?
  defp late?(_answered), do: false

  @doc "The one thing to do with it next, for its button. The money is asked about on its own page."
  @spec next(map()) :: map() | nil
  def next(%{id: id, state: :asked}), do: %{id: id, step: "approve", label: gettext("Approve")}

  def next(%{id: id, state: :approved}),
    do: %{id: id, step: "receive", label: gettext("It came back")}

  def next(%{id: id, state: state, wants: wants}) when state in [:received, :settling],
    do: %{id: id, step: "settle", label: settle(wants)}

  def next(_closed), do: nil

  defp settle(:money), do: gettext("Give the money back")
  defp settle(:credit), do: gettext("Give store credit")
  defp settle(:another), do: gettext("Send another one")

  @doc "What a row is read out as."
  @spec label(map()) :: String.t()
  def label(%{lines: lines, about_order: about}),
    do:
      gettext("{$return}, order {$number}",
        return: ReturnWords.title(lines),
        number: about[:number]
      )
end
