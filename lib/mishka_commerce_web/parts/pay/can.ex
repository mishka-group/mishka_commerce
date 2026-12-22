# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Pay.Can do
  @moduledoc """
  What a payment provider can do for a store, read from what it declares (`c:MishkaPay.Provider.capabilities/0`), so a
  provider of another package is told of as truly as ours. `line/1` draws one, and one answer of a check.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Pay.Keys
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaPay.Provider

  @doc "What the provider can do, and what it cannot."
  @spec of(String.t()) :: [%{key: atom(), yes: boolean(), title: String.t(), note: String.t()}]
  def of(id) do
    if Keys.by_hand?(id),
      do: by_hand(),
      else: for(key <- [:refund, :dispute, :tax, :customer], do: one(key, can?(id, key)))
  end

  defp can?(id, capability), do: match?({:ok, _provider}, Provider.capable(id, capability))

  defp one(:refund, yes),
    do:
      line(
        :refund,
        yes,
        gettext("Money given back"),
        gettext("Full or in part, back to the way the buyer paid")
      )

  defp one(:dispute, yes),
    do:
      line(
        :dispute,
        yes,
        gettext("Disputes answered here"),
        gettext("With the tracking and the emails as proof")
      )

  defp one(:tax, true),
    do:
      line(
        :tax,
        true,
        gettext("Tax worked out for each cart"),
        gettext("Its tax service answers the checkout")
      )

  defp one(:tax, false),
    do:
      line(:tax, false, gettext("Tax worked out for each cart"), gettext("It has no tax service"))

  defp one(:customer, yes),
    do:
      line(
        :customer,
        yes,
        gettext("Cards kept for the next order"),
        gettext("By the provider, never by the store")
      )

  defp by_hand do
    [
      line(
        :mark_paid,
        true,
        gettext("Marked as paid by hand"),
        gettext("When the money arrives")
      ),
      line(:refund, true, gettext("Money given back"), gettext("By hand, noted on the payment")),
      line(
        :fee,
        true,
        gettext("No provider fee"),
        gettext("The money never goes through a provider")
      ),
      line(:dispute, false, gettext("Disputes"), gettext("None: there is no card"))
    ]
  end

  defp line(key, yes, title, note), do: %{key: key, yes: yes, title: title, note: note}

  @doc "A line with a tick or a cross. The cross is said in words too, for who cannot see it."
  attr(:yes, :boolean, required: true)
  attr(:title, :string, required: true)
  attr(:note, :string, default: nil)
  attr(:testid, :string, default: nil)

  @spec line(map()) :: Phoenix.LiveView.Rendered.t()
  def line(assigns) do
    ~H"""
    <div class="flex items-start gap-2.5 py-1" data-testid={@testid} data-yes={to_string(@yes)}>
      <span class={[
        "flex size-5 flex-none items-center justify-center rounded-full",
        Design.tone(tone(@yes)).bg,
        Design.tone(tone(@yes)).fg
      ]}>
        <Components.glyph name={if @yes, do: "check", else: "x"} size={11} stroke="3" />
        <span class="sr-only">{if @yes, do: gettext("Yes"), else: gettext("No")}</span>
      </span>
      <span class="min-w-0">
        <span class="block text-[12.5px] font-bold text-[#17161a]">{@title}</span>
        <span :if={@note} class="block text-[11px] font-medium text-[#6f6d68]">{@note}</span>
      </span>
    </div>
    """
  end

  defp tone(true), do: :ok
  defp tone(false), do: :mute
end
