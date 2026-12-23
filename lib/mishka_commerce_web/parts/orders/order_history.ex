# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Orders.OrderHistory do
  @moduledoc "One line of what happened to an order (`MishkaCommerce.Orders.OrderEvent`), and one note of the team, in words."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerce.Money
  alias MishkaCommerceWeb.Parts.Orders.FlowWords
  alias MishkaCommerceWeb.Shared.DoneBy

  @doc "The entry of the timeline."
  @spec entry(map(), map()) :: map()
  def entry(%{kind: :note, words: words, done_by: person, at: at}, _state) do
    %{
      title: words,
      icon: "edit",
      tone: :mute,
      note: DoneBy.by(person),
      at: Localized.ago(at),
      at_full: at
    }
  end

  def entry(%{kind: kind, at: at} = event, _state) do
    {title, icon, tone} = event(kind, event)

    %{
      title: title,
      icon: icon,
      tone: tone,
      note: Bidi.dotted([event.words, waited(event), by(event)]),
      at: Localized.ago(at),
      at_full: at
    }
  end

  defp by(%{done_by: nil, by: :buyer}), do: gettext("By the buyer")
  defp by(%{done_by: nil, by: :system}), do: DoneBy.by(:system)
  defp by(%{done_by: nil}), do: nil
  defp by(%{done_by: person}), do: DoneBy.by(person)

  defp waited(%{kind: :step, waited_seconds: seconds}) when is_integer(seconds) and seconds > 59,
    do: gettext("waited {$time}", time: FlowWords.took(seconds))

  defp waited(_another), do: nil

  defp event(:placed, %{facts: %{"no_discount" => "" <> why}}),
    do: {gettext("Placed, without the discount: {$why}", why: why), "cart", :warn}

  defp event(:placed, _event), do: {gettext("Placed"), "cart", :info}
  defp event(:money, %{facts: facts}), do: money(facts["payment_state"], facts)
  defp event(:step, %{step_key: "paid"}), do: {gettext("Paid, so it can be packed"), "card", :ok}
  defp event(:step, %{step_key: "packed"}), do: {gettext("Packed"), "box", :info}
  defp event(:step, %{step_key: "shipped"}), do: {gettext("On its way"), "truck", :info}

  defp event(:step, %{step_key: "delivered"}),
    do: {gettext("Delivered. The order is done"), "check", :ok}

  defp event(:step, event), do: {step(event), "list", :info}

  defp event(:step_back, event),
    do: {gettext("Taken back to {$step}", step: step(event)), "undo", :mute}

  defp event(:hold, _event), do: {gettext("Put on hold"), "pause", :warn}
  defp event(:release, _event), do: {gettext("Released from the hold"), "play", :ok}

  defp event(:goes_on_unpaid, %{facts: facts}),
    do:
      {gettext("Goes on, though {$missing} is missing", missing: said(facts, "missing_minor")),
       "play", :warn}

  defp event(:cancelled, %{facts: %{"what" => "unpaid"}}),
    do: {gettext("Canceled: its money never came"), "x", :bad}

  defp event(:cancelled, %{facts: %{"credit_minor" => minor} = facts}) when is_integer(minor),
    do:
      {gettext(
         "Canceled. {$credit} of store credit is in a currency the store no longer has: give it to the buyer by hand",
         credit: said(facts, "credit_minor")
       ), "warn", :bad}

  defp event(:cancelled, _event), do: {gettext("Canceled"), "x", :bad}

  defp event(:changed, %{facts: facts}),
    do:
      {gettext("Changed: it cost {$before}, and costs {$now} now",
         before: said(facts, "total_before_minor"),
         now: said(facts, "total_minor")
       ), "edit", :info}

  defp event(:risk_answered, _event),
    do: {gettext("The risk was looked at, and it is fine"), "shield", :ok}

  defp event(:look_again, _event),
    do: {gettext("The risk is to be looked at again"), "shield", :warn}

  defp money("paid", facts),
    do: {gettext("{$paid} came in", paid: said(facts, "paid_minor")), "coin", :ok}

  defp money("part_paid", facts),
    do:
      {gettext("{$paid} came in. It is not all of it", paid: said(facts, "paid_minor")), "coin",
       :warn}

  defp money("held", _facts), do: {gettext("The money is held on the card"), "card", :info}

  defp money(state, facts) when state in ["partly_refunded", "refunded"],
    do:
      {gettext("{$back} went back to the buyer", back: said(facts, "refunded_minor")), "back",
       :info}

  defp money("failed", _facts), do: {gettext("The payment failed"), "warn", :bad}
  defp money("on_delivery", _facts), do: {gettext("It is paid at the door"), "truck", :info}
  defp money(_waits, _facts), do: {gettext("Waits for its money"), "clock", :mute}

  defp said(%{"currency" => currency} = facts, name) do
    case Money.new(facts[name] || 0, currency) do
      {:ok, money} -> Money.format(money)
      _no_currency -> "#{facts[name]} #{currency}"
    end
  end

  defp said(_facts, _name), do: gettext("a part")

  defp step(%{step_label: label}), do: label
end
