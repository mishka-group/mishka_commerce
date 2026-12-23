# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Orders.FlowWords do
  @moduledoc "The words of the steps orders go through: who does one, how long it takes, where it comes from."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized

  @doc "Who does a step. A plugin's own word stands as it is."
  @spec who(String.t()) :: String.t()
  def who("buyer"), do: gettext("The buyer")
  def who("provider"), do: gettext("The payment provider")
  def who("warehouse"), do: gettext("Warehouse team")
  def who("packing"), do: gettext("Packing team")
  def who("support"), do: gettext("Support team")
  def who("courier"), do: gettext("The courier")
  def who("nobody"), do: gettext("Nobody, it happens by itself")
  def who(word), do: word

  @doc "A time in the unit people would say it in: minutes, hours, or days from two on."
  @spec took(non_neg_integer()) :: String.t()
  def took(0), do: gettext("At once")
  def took(seconds) when seconds < 3_600, do: minutes(max(round(seconds / 60), 1))
  def took(seconds) when seconds < 172_800, do: hours(tenth(seconds / 3_600))
  def took(seconds), do: days(tenth(seconds / 86_400))

  @doc "The target of a step."
  @spec target(non_neg_integer()) :: String.t()
  def target(0), do: gettext("No target")
  def target(hours), do: gettext("Within {$time}", time: took(hours * 3_600))

  @doc "The time of a target alone, under words that say it is one."
  @spec within(non_neg_integer()) :: String.t()
  def within(0), do: gettext("No target")
  def within(hours), do: took(hours * 3_600)

  defp tenth(number) do
    rounded = Float.round(number, 1)
    if rounded == trunc(rounded), do: trunc(rounded), else: rounded
  end

  defp minutes(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} minute}}\n* {{{$count} minutes}}",
      count: count
    )
  end

  defp hours(count) do
    gettext(".input {$count :number}\n.match $count\none {{{$count} hour}}\n* {{{$count} hours}}",
      count: count
    )
  end

  defp days(count) do
    gettext(".input {$count :number}\n.match $count\none {{{$count} day}}\n* {{{$count} days}}",
      count: count
    )
  end

  @doc "How many steps."
  @spec steps(non_neg_integer()) :: String.t()
  def steps(count) do
    gettext(".input {$count :number}\n.match $count\none {{{$count} step}}\n* {{{$count} steps}}",
      count: count
    )
  end

  @doc "How many orders."
  @spec orders(non_neg_integer()) :: String.t()
  def orders(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} order}}\n* {{{$count} orders}}",
      count: count
    )
  end

  @doc "How many orders wait at a step, or came to the last one."
  @spec waiting(non_neg_integer(), boolean()) :: String.t()
  def waiting(0, true), do: gettext("No order arrived yet")
  def waiting(0, false), do: gettext("No order waits")

  def waiting(count, true) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} order arrived}}\n* {{{$count} orders arrived}}",
      count: count
    )
  end

  def waiting(count, false) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} order waits}}\n* {{{$count} orders wait}}",
      count: count
    )
  end

  @doc "Where a step comes from, in one word and in a sentence."
  @spec source(:core | :plugin | :store) :: {String.t(), String.t()}
  def source(:core),
    do: {gettext("Always there"), gettext("Comes with Commerce. Every order goes through it.")}

  def source(:plugin),
    do: {gettext("From an add-on"), gettext("Added by a plugin. It leaves with the plugin.")}

  def source(:store),
    do: {gettext("Yours"), gettext("Added on this page. It can be moved and deleted.")}

  @doc "Why a step keeps its place."
  @spec fixed(map()) :: String.t()
  def fixed(%{kind: :plugin, label: name}) do
    gettext(
      "{$step} comes from a plugin. It keeps the place the plugin gave it, and leaves with the plugin when that is switched off for this store.",
      step: name
    )
  end

  def fixed(%{kind: :core, label: name}) do
    gettext(
      "{$step} is always there. Every order goes through it, so it keeps its place and cannot be deleted. You can rename it.",
      step: name
    )
  end

  @doc "A number for people."
  @spec number(number()) :: String.t()
  def number(number), do: Localized.number(number)
end
