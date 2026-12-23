# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Stock.BatchCard do
  @moduledoc """
  One batch on its way (`MishkaCommerce.Stock.Fragments.BatchTable` in `MishkaCommerceWeb.Templates.Gallery`):
  what it is, when it comes, the first lines, and what it does for the store when it is received.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Parts.Stock.{List, Words}
  alias MishkaCommerceWeb.Shared.StoreName
  alias MishkaCommerceWeb.Templates.Parts

  @doc "What the card draws."
  @spec entry(map(), map()) :: map()
  def entry(batch, %{current_user: user}) do
    days = batch.due_in
    store = if is_nil(user.site_id), do: StoreName.of(batch.site_id)

    %{
      name: batch.name,
      from: Bidi.dotted([batch.supplier, batch.note, store]),
      when: comes(batch.expected_on, days),
      tone: tone(days),
      lines: batch.first_lines,
      more: batch.line_count - length(batch.first_lines),
      sum: sum(batch)
    }
  end

  defp tone(days) when days < 0, do: :warn
  defp tone(days) when days <= 2, do: :ok
  defp tone(_days), do: :mute

  defp comes(_day, 0), do: gettext("today")

  defp comes(day, days) when days < 0,
    do: gettext("late, {$day}", day: Localized.date(day, :MMMd))

  defp comes(day, days),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$day}, in {$count} day}}\n* {{{$day}, in {$count} days}}",
        day: Localized.date(day, :MMMd),
        count: days
      )

  defp sum(batch) do
    Bidi.listed([
      Words.units(batch.units),
      if(batch.brings_back > 0, do: brings_back(batch.brings_back)),
      if(batch.waiting > 0, do: Words.waits(batch.waiting))
    ])
  end

  defp brings_back(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{brings back {$count} sold out variant}}\n* {{brings back {$count} sold out variants}}",
      count: count
    )
  end

  @doc "Whether the reader receives a batch."
  @spec keeps?(map() | nil, map()) :: boolean()
  def keeps?(_batch, %{current_user: user}), do: List.keeper?(user)

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div class="flex h-full flex-col gap-[9px] rounded-xl border border-[#ecebe6] bg-[#faf9f6] px-3.5 py-[13px]">
      <div class="flex items-start gap-[11px]">
        <Components.tile icon="truck" tone={@entry.tone} size={36} />
        <div class="min-w-0 flex-1">
          <div class="text-[13px] font-bold [overflow-wrap:anywhere] text-[#17161a]">
            <bdi>{@entry.name}</bdi>
          </div>
          <div class="text-[11.5px] font-medium text-[#6f6d68]"><bdi>{@entry.from}</bdi></div>
        </div>
        <Components.pill entry={Design.pill(@entry.tone, @entry.when)} />
      </div>
      <div class="flex flex-1 flex-col gap-1">
        <div
          :for={line <- @entry.lines}
          class="flex items-center gap-2 text-xs font-semibold text-[#3a382f]"
        >
          <Components.swatch look={line.shelf && line.shelf.look} size={16} class="rounded-[5px]!" />
          <span class="min-w-0 flex-1 truncate">{Words.whole(line.shelf)}</span>
          <span class="font-extrabold text-[#177a53]">{Words.signed(line.quantity)}</span>
        </div>
        <div :if={@entry.more > 0} class="text-[11.5px] font-medium text-[#6f6d68]">
          {gettext("and {$variants} more", variants: Words.variants(@entry.more))}
        </div>
      </div>
      <div class="flex items-center justify-between gap-2.5 pt-0.5">
        <span class="min-w-0 flex-1 text-[11.5px] font-medium text-[#6f6d68]">{@entry.sum}</span>
        <Parts.row_buttons
          :if={@table.actions?}
          table={@table}
          record={@record}
          class="flex-none max-[640px]:[&_button]:min-h-11"
        />
      </div>
    </div>
    """
  end

  @doc "The question before a batch goes on the shelf."
  @spec receive_title(map()) :: String.t()
  def receive_title(batch), do: gettext("Receive {$batch}?", batch: batch.name)

  @doc "What receiving it does."
  @spec receive_body(map()) :: String.t()
  def receive_body(batch) do
    [
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} unit goes on the shelf now: {$lines}.}}\n* {{{$count} units go on the shelf now: {$lines}.}}",
        count: batch.units,
        lines: lines(batch)
      ),
      batch.brings_back > 0 && gettext("Buyers can order what was sold out again."),
      batch.waiting > 0 && gettext("Whoever waits for one of them is told that it is back.")
    ]
    |> Enum.filter(&is_binary/1)
    |> Enum.join(" ")
  end

  defp lines(%{first_lines: lines, line_count: count}) do
    named = Enum.map_join(lines, "; ", &Words.times(&1.quantity, &1.shelf))
    if count > length(lines), do: named <> "; …", else: named
  end

  @doc "The question before a batch is given up."
  @spec cancel_title(map()) :: String.t()
  def cancel_title(batch), do: gettext("{$batch} does not come?", batch: batch.name)

  @doc "What giving it up does."
  @spec cancel_body(map()) :: String.t()
  def cancel_body(_batch),
    do:
      gettext("It leaves this list and nothing on the shelf changes. This cannot be taken back.")

  @doc "The button that reads the next batches."
  @spec more() :: String.t()
  def more, do: gettext("Show more batches")

  @doc "Under the words of an empty list."
  @spec empty_text() :: String.t()
  def empty_text,
    do: gettext("Say what you ordered or are making, and every number here counts on it.")
end
