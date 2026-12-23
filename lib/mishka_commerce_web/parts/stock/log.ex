# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Stock.Log do
  @moduledoc "The lines of \"What moved\" (`MishkaCommerce.Stock.Fragments.MoveTable`)."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Stock.Words
  alias MishkaCommerceWeb.Shared.{DoneBy, StoreName}

  @orders [:sold, :returned]

  @doc "The units, green for what came and red for what went. A move between places is neither."
  @spec quantity(map()) :: Phoenix.LiveView.Rendered.t()
  def quantity(%{kind: :moved_out} = move), do: figure(units(move), "text-[#6f6d68]")

  def quantity(%{quantity: units} = move) when units > 0,
    do: figure(units(move), "text-[#177a53]")

  def quantity(move), do: figure(units(move), "text-[#a23a52]")

  @doc "The units as people write them: +12, -3, and 5 for a move between places."
  @spec units(map()) :: String.t()
  def units(%{quantity: units, kind: :moved_out}), do: Localized.number(-units)
  def units(%{quantity: units}), do: Words.signed(units)

  defp figure(words, class) do
    assigns = %{__changed__: nil, words: words, class: class}

    ~H"""
    <span class={["text-sm font-semibold", @class, Components.space_font()]}>{@words}</span>
    """
  end

  @doc "Which variant, and who did it or where it went."
  @spec what(map(), map()) :: Phoenix.LiveView.Rendered.t()
  def what(move, state) do
    store = if is_nil(state.current_user.site_id), do: StoreName.of(move.site_id)

    assigns = %{
      __changed__: nil,
      name: Words.whole(move.shelf),
      note: note(move, store),
      look: move.shelf && move.shelf.look
    }

    ~H"""
    <span class="flex min-w-0 items-center gap-2.5">
      <Components.swatch look={@look} size={26} class="rounded-[8px]!" />
      <span class="block min-w-0">
        <span class="block truncate text-[12.5px] font-bold text-[#17161a] max-[980px]:whitespace-normal"><bdi>{@name}</bdi></span>
        <span class="block truncate text-[11px] font-medium text-[#6f6d68] max-[980px]:whitespace-normal"><bdi>{@note}</bdi></span>
      </span>
    </span>
    """
  end

  @doc "Its note, where it went, who did it, and the store when one is given."
  @spec note(map(), String.t() | nil) :: String.t() | nil
  def note(move, store \\ nil) do
    Bidi.dotted([move.note, went(move), who(move), store])
  end

  defp went(%{kind: :moved_out, location: %{name: from}, to_place: to}) when is_binary(to),
    do: gettext("From {$from} to {$to}", from: from, to: to)

  defp went(_stays), do: nil

  defp who(%{by: nil, kind: :sold}), do: gettext("Sent to a buyer")
  defp who(%{by: nil, actor_id: nil}), do: DoneBy.who(:system)
  defp who(%{by: person}), do: DoneBy.who(person)

  @doc "Why it changed."
  @spec why(map()) :: Phoenix.LiveView.Rendered.t()
  def why(%{kind: kind}) do
    {label, tone} = Words.kind(kind)
    assigns = %{__changed__: nil, entry: MishkaCommerceWeb.Design.pill(tone, label)}

    ~H"""
    <Components.pill entry={@entry} />
    """
  end

  @doc "When, as people say it, with the exact time of the store on hover."
  @spec at(map()) :: Phoenix.LiveView.Rendered.t()
  def at(%{store_time: at}) do
    assigns = %{__changed__: nil, at: at}

    ~H"""
    <time
      datetime={DateTime.to_iso8601(@at)}
      title={Localized.datetime(@at)}
      class={["text-[10.5px] whitespace-nowrap text-[#5c5a54]", Components.mono_font()]}
    >
      {Localized.ago(@at)}
    </time>
    """
  end

  @doc "The lines by hand, or those of orders."
  @spec of_way(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def of_way(query, "hand", _state), do: Ash.Query.filter(query, kind not in ^@orders)
  def of_way(query, "orders", _state), do: Ash.Query.filter(query, kind in ^@orders)
  def of_way(query, _all, _state), do: query

  @doc "The button that reads older lines."
  @spec more() :: String.t()
  def more, do: gettext("Show more")
end
