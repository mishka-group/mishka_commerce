# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Orders.OrderHistory do
  @moduledoc "One line of what happened to an order (`MishkaCommerce.Orders.OrderEvent`), and one note of the team, in words."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Helpers.Bidi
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

  defp event(:step, %{step_key: "paid", facts: %{"payment_state" => _still_owed}}),
    do: {gettext("It goes on, and its money comes later"), "play", :info}

  defp event(:step, %{step_key: "paid"}), do: {gettext("Paid, so it goes on"), "card", :ok}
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
      {gettext("Goes on, though {$missing} is missing", missing: said(facts, "missing")), "play",
       :warn}

  defp event(:cancelled, %{facts: %{"what" => "unpaid"}}),
    do: {gettext("Canceled: its money never came"), "x", :bad}

  defp event(:cancelled, %{facts: %{"credit" => %{}} = facts}),
    do:
      {gettext(
         "Canceled. {$credit} of store credit is in a currency the store no longer has: give it to the buyer by hand",
         credit: said(facts, "credit")
       ), "warn", :bad}

  defp event(:cancelled, _event), do: {gettext("Canceled"), "x", :bad}

  defp event(:changed, %{facts: facts}),
    do:
      {gettext("Changed: it cost {$before}, and costs {$now} now",
         before: said(facts, "total_before"),
         now: said(facts, "total")
       ), "edit", :info}

  defp event(:risk_answered, _event),
    do: {gettext("The risk was looked at, and it is fine"), "shield", :ok}

  defp event(:look_again, _event),
    do: {gettext("The risk is to be looked at again"), "shield", :warn}

  defp event(:parcel, %{facts: %{"what" => "sent_again", "parcel" => part, "other" => other}}) do
    {gettext("What was in parcel {$number} is sent again with {$order}",
       number: Localized.number(part),
       order: other
     ), "box", :info}
  end

  defp event(:parcel, %{facts: %{"what" => "in_place_of", "other" => other}}),
    do: {gettext("It is sent in place of a parcel of {$number}", number: other), "box", :info}

  defp event(:parcel, %{facts: %{"what" => what, "parcel" => part}}),
    do: parcel(what, Localized.number(part))

  defp event(:return, %{facts: %{"what" => what} = facts}), do: came(what, facts)

  defp came("asked", _facts), do: {gettext("Something is to come back"), "undo", :info}
  defp came("approved", _facts), do: {gettext("The return is approved"), "check", :ok}

  defp came("unapproved", _facts),
    do: {gettext("The yes to the return is taken back"), "undo", :mute}

  defp came("declined", _facts), do: {gettext("The return is declined"), "x", :bad}
  defp came("came_back", _facts), do: {gettext("It came back and is for sale again"), "box", :ok}
  defp came("written_off", _facts), do: {gettext("It came back and is written off"), "box", :warn}
  defp came("not_back", _facts), do: {gettext("It did not come back after all"), "undo", :mute}

  defp came("another", %{"other" => number}),
    do: {gettext("Another one is sent with {$number}", number: number), "truck", :ok}

  defp came("another_back", _facts),
    do: {gettext("Another one is not sent after all"), "undo", :mute}

  defp came("credit", facts),
    do: {gettext("{$amount} went on their account", amount: said(facts, "credit")), "coin", :ok}

  defp came("refunded", facts) do
    {gettext("The return is settled with {$amount}", amount: said(facts, "back")), "coin", :ok}
  end

  defp came(_another, _facts), do: {gettext("The return went on"), "undo", :info}

  defp parcel("packed", part),
    do: {gettext("Parcel {$number} was packed", number: part), "box", :info}

  defp parcel("opened", part),
    do: {gettext("Parcel {$number} was opened again", number: part), "undo", :mute}

  defp parcel("picked_up", part),
    do: {gettext("The courier has parcel {$number}", number: part), "truck", :info}

  defp parcel("out", part),
    do: {gettext("Parcel {$number} is on the van to the buyer", number: part), "truck", :info}

  defp parcel("taken_back", part),
    do: {gettext("Parcel {$number} did not leave after all", number: part), "undo", :mute}

  defp parcel("not_arrived", part),
    do: {gettext("Parcel {$number} did not arrive after all", number: part), "undo", :mute}

  defp parcel(what, part) when what in ["delivered", "given"],
    do: {gettext("The buyer has parcel {$number}", number: part), "check", :ok}

  defp parcel("lost", part), do: {gettext("Parcel {$number} is lost", number: part), "warn", :bad}

  defp parcel("back", part),
    do: {gettext("Parcel {$number} came back", number: part), "undo", :warn}

  defp parcel("asked", part),
    do:
      {gettext("The courier was asked where parcel {$number} is", number: part), "search", :info}

  defp parcel(_reported, part),
    do:
      {gettext("The courier was told what went wrong with parcel {$number}", number: part),
       "warn", :warn}

  defp money("held", _facts), do: {gettext("The money is held on the card"), "card", :info}

  defp money("failed", _facts), do: {gettext("The payment failed"), "warn", :bad}

  defp money("on_delivery", _facts),
    do: {gettext("It is paid when the buyer gets it"), "truck", :info}

  defp money("awaiting", _facts), do: {gettext("Waits for its money"), "clock", :mute}

  defp money(state, facts) do
    cond do
      any?(facts, "more_refunded") ->
        {gettext("{$back} went back to the buyer", back: said(facts, "more_refunded")), "back",
         :info}

      not any?(facts, "more_paid") ->
        {gettext("Its money was counted again"), "coin", :info}

      state == "part_paid" ->
        {gettext("{$paid} came in. It is not all of it", paid: said(facts, "more_paid")), "coin",
         :warn}

      true ->
        {gettext("{$paid} came in", paid: said(facts, "more_paid")), "coin", :ok}
    end
  end

  defp any?(facts, name) do
    case Amount.held(facts[name]) do
      nil -> false
      amount -> Money.positive?(amount)
    end
  end

  defp said(facts, name) do
    case Amount.held(facts[name]) do
      nil -> gettext("a part")
      amount -> Amount.words(amount)
    end
  end

  defp step(%{step_label: label}), do: label
end
