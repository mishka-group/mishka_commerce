# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Pay.WayEntry do
  @moduledoc "What the line of a way to pay says (`MishkaCommerce.Pay.WayRow` in `StepCards`), and its switch."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Parts.Pay.Words

  @doc "The line of `row`: who brings it on Payments, what the buyer is told on the page of its provider."
  @spec entry(map(), map()) :: map()
  def entry(row, _state) do
    %{
      name: row.name,
      icon: row.icon,
      tone: if(row.offered and row.open, do: :info, else: :mute),
      note: note(row),
      share: row.share && round(row.share * 100),
      rate: rate(row.sums.rate),
      off?: not (row.offered and row.open)
    }
  end

  @doc "The names over the columns of the ways on Payments."
  @spec head() :: %{name: String.t(), share: String.t(), rate: String.t()}
  def head do
    %{
      name: gettext("Way to pay"),
      share: gettext("Of the payments"),
      rate: gettext("Go through")
    }
  end

  defp note(%{movable: true, open: false, provider_name: name}),
    do: gettext("{$provider} is not connected", provider: name)

  defp note(%{movable: true, provider_name: name}), do: name
  defp note(%{by_hand: true, buyer_text: text}) when is_binary(text), do: text
  defp note(%{summary: summary}), do: summary

  defp rate(nil), do: nil

  defp rate(rate) do
    %{
      text: Words.percent(rate),
      tone: Words.tone(rate),
      label: gettext("{$part} of the payments go through", part: Words.percent(rate))
    }
  end

  @doc "The switch of a way. One whose provider takes no payments says so."
  @spec switch(map()) :: map()
  def switch(%{id: id, name: name, open: true, offered: offered}),
    do: %{id: id, on: offered, label: offer(name)}

  def switch(%{id: id, name: name, provider_name: provider}) do
    %{
      id: id,
      on: false,
      label: offer(name),
      locked: gettext("{$provider} is not connected. Connect it first.", provider: provider)
    }
  end

  defp offer(name), do: gettext("Offer {$way}", way: name)

  @doc "The line under the words of an empty list."
  @spec empty() :: String.t()
  def empty, do: gettext("Connect a provider, and its ways to pay stand here.")
end
