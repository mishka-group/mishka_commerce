# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Carts.List do
  @moduledoc "What the list of left carts draws and asks (`MishkaCommerce.Carts.Fragments.LeftList`): its cells, its filters and which button a row has."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Amount
  alias MishkaCommerceWeb.Components

  @doc "The name, with the email under it or why there is none."
  @spec who(map()) :: Phoenix.LiveView.Rendered.t()
  def who(cart) do
    name = said(cart.name)
    email = said(cart.email)

    assigns = %{
      __changed__: nil,
      name: name || email || gettext("A visitor"),
      under: under(name, email),
      path: "/admin/dashboard/commerce/carts/#{cart.id}"
    }

    ~H"""
    <span class="block min-w-0">
      <span class="block truncate text-[13px] font-bold text-[#17161a]">
        <.link navigate={@path} class="text-inherit no-underline hover:underline"><bdi>{@name}</bdi></.link>
      </span>
      <span :if={@under} class="block truncate text-[11.5px] font-medium text-[#6f6d68]">
        <bdi>{@under}</bdi>
      </span>
    </span>
    """
  end

  defp said("" <> text) when text != "", do: text
  defp said(%Ash.CiString{} = text), do: text |> to_string() |> said()
  defp said(_nothing_or_hidden), do: nil

  defp under(nil, nil), do: gettext("gave no email")
  defp under(nil, _email), do: gettext("gave no name")
  defp under(_name, nil), do: gettext("gave no email")
  defp under(_name, email), do: email

  @doc "The first thing in the cart, and how many more there are."
  @spec holds(map()) :: Phoenix.LiveView.Rendered.t()
  def holds(%{holds: first, lines_count: lines, units: units}) do
    assigns = %{
      __changed__: nil,
      first: first || gettext("Something that is not sold any more"),
      items: items(units || 0),
      more: max(lines - 1, 0)
    }

    ~H"""
    <span class="block truncate text-[12.5px] font-semibold text-[#17161a]"><bdi>{@first}</bdi></span>
    <span class="block text-[11px] font-medium text-[#6f6d68]">
      {@items}<span :if={@more > 0}>{gettext("+{$count} more", count: @more)}</span>
    </span>
    """
  end

  @doc "How many things."
  @spec items(non_neg_integer()) :: String.t()
  def items(count) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} item}}
      *   {{{$count} items}}\
      """,
      count: count
    )
  end

  @doc "What it was worth as it was left."
  @spec worth(map()) :: Phoenix.LiveView.Rendered.t()
  def worth(%{goods_worth: worth}) do
    assigns = %{__changed__: nil, worth: worth && Amount.words(worth)}

    ~H"""
    <span class={["block text-[13px] font-semibold text-[#17161a]", Components.space_font()]}>
      {@worth || "–"}
    </span>
    """
  end

  @doc "How far the buyer came."
  @spec stage(map()) :: String.t()
  def stage(%{stage: stage}), do: stage_words(stage)

  @doc "A step of the checkout in words."
  @spec stage_words(atom()) :: String.t()
  def stage_words(:cart), do: gettext("Cart")
  def stage_words(:contact), do: gettext("Details")
  def stage_words(:delivery), do: gettext("Delivery")
  def stage_words(:payment), do: gettext("Payment")

  @doc "How long ago it was left."
  @spec ago(map()) :: String.t()
  def ago(%{left_at: nil}), do: "–"
  def ago(%{left_at: at}), do: Localized.ago(at)

  @doc "The tabs of the list, beside All."
  @spec state_options() :: [{String.t(), String.t()}]
  def state_options do
    [
      {gettext("Can be reminded"), "open"},
      {gettext("Reminded"), "reminded"},
      {gettext("No email"), "no_email"},
      {gettext("No yes to emails"), "no_yes"},
      {gettext("Won back"), "won"}
    ]
  end

  @doc "One tab."
  @spec by_state(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  for state <- [:open, :reminded, :no_email, :no_yes, :won] do
    def by_state(query, unquote(to_string(state)), _state),
      do: Ash.Query.filter(query, standing == unquote(state))
  end

  def by_state(query, _all, _state), do: query

  @doc "The carts whose buyer or whose goods hold the text."
  @spec by_text(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def by_text(query, text, _state) when is_binary(text) do
    case text |> String.trim() |> String.slice(0, 200) do
      "" ->
        query

      text ->
        Ash.Query.filter(query, found_by(text: ^text))
    end
  end

  def by_text(query, _none, _state), do: query

  @doc "The steps to filter by."
  @spec stage_options() :: [{String.t(), String.t()}]
  def stage_options do
    [
      {gettext("In the cart"), "cart"},
      {gettext("At their details"), "contact"},
      {gettext("At the delivery step"), "delivery"},
      {gettext("At the payment step"), "payment"}
    ]
  end

  @doc "Those that stopped at one step."
  @spec by_stage(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  for stage <- [:cart, :contact, :delivery, :payment] do
    def by_stage(query, unquote(to_string(stage)), _state),
      do: Ash.Query.filter(query, stage == unquote(stage))
  end

  def by_stage(query, _any, _state), do: query

  @doc "Whether a person may send this buyer a reminder. It is asked again as they press."
  @spec can_remind?(map(), term()) :: boolean()
  def can_remind?(%{standing: standing, writes: writes}, _state),
    do: standing in [:open, :reminded] and writes

  @doc "Whether it is still a cart."
  @spec open?(map(), term()) :: boolean()
  def open?(%{standing: standing}, _state), do: standing != :won

  @doc false
  def found(count) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} cart}}
      *   {{{$count} carts}}\
      """,
      count: count
    )
  end

  @doc false
  def more, do: gettext("Show more carts")

  @doc false
  def empty_text, do: gettext("A cart lands here when its buyer went away without paying.")
end
