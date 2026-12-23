# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Orders.OrderBanner do
  @moduledoc """
  What waits most on an order, in one sentence with at most two buttons, at the top of its page. Only one of these is said, the first that is so:
  a dispute, a hold, a risk, too much money, a missing part, money that did not come, money at the door, money that went back, and the end.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerce.Money
  alias MishkaCommerceWeb.Parts.Orders.{Desk, OrderWords}

  @type button :: %{event: String.t(), label: String.t(), primary: boolean()}
  @type t :: %{
          key: atom(),
          tone: atom(),
          icon: String.t(),
          title: String.t(),
          text: String.t() | nil,
          buttons: [button()]
        }

  @doc "The banner of the order, or nil when nothing waits."
  @spec of(struct(), Desk.t()) :: t() | nil
  def of(order, desk) do
    ([&disputed/2, &held/2, &risky/2, &too_much/2, &ended/2] ++
       [&part_paid/2, &unpaid/2, &at_the_door/2, &refunded/2])
    |> Enum.find_value(& &1.(order, desk))
  end

  defp disputed(%{disputed: true}, _desk) do
    banner(
      :disputed,
      :bad,
      "gavel",
      gettext("The buyer's bank asks for this money back"),
      gettext(
        "Do not send the parcel. Answer the bank on the page of your payment provider, with the tracking as proof."
      ),
      []
    )
  end

  defp disputed(_order, _desk), do: nil

  defp held(%{state: :on_hold, held_for: :risk}, %{can: can} = desk) do
    banner(
      :held_for_risk,
      :bad,
      "shield",
      gettext("On hold: the payment looks very risky"),
      gettext(
        "The payment provider says so. Look at the name, the email and the address. Do they belong together? Then release it. If not, cancel it before anything is sent."
      ),
      [button(can.release, "release", gettext("It is fine, release it"), true), cancel(desk)]
    )
  end

  defp held(%{state: :on_hold, hold_reason: reason}, _desk) do
    banner(
      :held,
      :warn,
      "pause",
      gettext("On hold: nobody can pack or send it"),
      reason,
      []
    )
  end

  defp held(_order, _desk), do: nil

  defp risky(%{risk: :highest, risk_answered_at: nil, state: :open}, %{can: can} = desk) do
    banner(
      :risky,
      :bad,
      "shield",
      gettext("The payment looks very risky"),
      gettext("Look at the name, the email and the address before you send it."),
      [button(can.answer, "risk_fine", gettext("It is fine"), true), cancel(desk)]
    )
  end

  defp risky(_order, _desk), do: nil

  defp too_much(_order, %{money: %{too_much: %{minor: minor} = money}, can: can})
       when minor > 0 do
    amount = Money.format(money)

    banner(
      :too_much,
      :warn,
      "coin",
      gettext("The store has {$amount} more than this order costs", amount: amount),
      gettext("It is the buyer's. Give it back."),
      [button(can.refund, "ask_too_much", gettext("Give {$amount} back", amount: amount), true)]
    )
  end

  defp too_much(_order, _desk), do: nil

  defp ended(%{state: :ended, end_reason: reason} = order, %{late: late}) do
    banner(
      :ended,
      :mute,
      "x",
      gettext("This order was canceled on {$day}", day: day(order.ended_at, order)),
      joined([
        reason || gettext("Its stock is for sale again."),
        if(late == [], do: gettext("Nothing is left to do."))
      ]),
      []
    )
  end

  defp ended(_order, _desk), do: nil

  defp part_paid(%{payment_state: :part_paid, goes_on_unpaid_at: nil} = order, desk) do
    %{can: can, money: money} = desk

    banner(
      :part_paid,
      :warn,
      "coin",
      gettext("{$missing} of {$total} is still to pay",
        missing: Money.format(money.missing),
        total: Money.format(money.total)
      ),
      rest(order, can),
      [
        button(can.came, "ask_came", gettext("The rest came"), true),
        button(can.link, "payment_link", gettext("Make a payment link"), not can.came),
        button(can.go_on, "ask_go_on", gettext("Let it go on"), false)
      ]
    )
  end

  defp part_paid(%{payment_state: :part_paid, state: state}, %{money: money, can: can})
       when state != :done do
    banner(
      :goes_on,
      :info,
      "play",
      gettext("It goes on, though {$missing} is not paid", missing: Money.format(money.missing)),
      gettext("Somebody of your team decided so. You can still ask for the rest."),
      [
        button(can.came, "ask_came", gettext("The rest came"), true),
        button(can.link, "payment_link", gettext("Make a payment link"), false)
      ]
    )
  end

  defp part_paid(_order, _desk), do: nil

  defp unpaid(%{payment_state: :failed}, %{can: can} = desk) do
    banner(
      :failed,
      :bad,
      "warn",
      gettext("The payment failed"),
      if(can.link,
        do:
          gettext(
            "No money came. Send the buyer a link to pay again, or cancel the order so its stock is for sale."
          ),
        else: gettext("No money came. Cancel the order, so its stock is for sale again.")
      ),
      [button(can.link, "payment_link", gettext("Make a payment link"), true), cancel(desk)]
    )
  end

  defp unpaid(%{payment_state: :awaiting} = order, %{can: can} = desk) do
    way = OrderWords.way(order.payment_way, order.site_id)

    if can.came do
      banner(
        :waits_by_hand,
        :warn,
        "clock",
        gettext("Waits for the money: {$way}", way: way),
        joined([
          gettext("Press the button once {$amount} is there.",
            amount: Money.format(desk.money.missing)
          ),
          OrderWords.once_paid(order),
          until(order)
        ]),
        [button(true, "ask_came", gettext("The money came"), true), cancel(desk)]
      )
    else
      banner(
        :unpaid,
        :warn,
        "clock",
        gettext("Not paid yet: {$amount}", amount: Money.format(desk.money.missing)),
        joined([waits(can), until(order)]),
        [button(can.link, "payment_link", gettext("Make a payment link"), true), cancel(desk)]
      )
    end
  end

  defp unpaid(_order, _desk), do: nil

  defp rest(%{stage: :placed}, %{link: true}),
    do:
      gettext(
        "The order waits for the rest. Send the buyer a link to pay it, or let the order go on without it."
      )

  defp rest(%{stage: :placed}, _no_link),
    do:
      gettext(
        "The order waits for the rest. Ask the buyer for it, or let the order go on without it."
      )

  defp rest(_on_its_way, %{link: true}),
    do: gettext("Send the buyer a link to pay the rest, or let the order go on without it.")

  defp rest(_on_its_way, _no_link),
    do: gettext("Ask the buyer for the rest, or let the order go on without it.")

  defp waits(%{link: true}), do: gettext("Send the buyer a link to pay it.")
  defp waits(_no_link), do: gettext("It goes on once its money is there.")

  defp until(%{unpaid_until: nil}), do: nil

  defp until(%{unpaid_until: at} = order),
    do: gettext("If nothing comes, it is canceled by itself on {$day}.", day: day(at, order))

  defp at_the_door(%{payment_state: :on_delivery} = order, %{can: can} = desk) do
    banner(
      :on_delivery,
      :info,
      "coin",
      gettext("The buyer pays {$amount} when they get it",
        amount: Money.format(desk.money.total)
      ),
      if(order.state == :done,
        do: gettext("It is there. Press the button once you have the money."),
        else: gettext("Send it as usual. Press the button once you have the money.")
      ),
      [button(can.came, "ask_came", gettext("The money came"), order.state == :done)]
    )
  end

  defp at_the_door(_order, _desk), do: nil

  defp refunded(%{payment_state: :refunded}, _desk) do
    banner(
      :refunded,
      :mute,
      "back",
      gettext("All its money went back to the buyer"),
      gettext("A new charge is a new order."),
      []
    )
  end

  defp refunded(_order, _desk), do: nil

  defp cancel(%{can: %{cancel: :refund}}),
    do: button(true, "ask_cancel", gettext("Cancel and refund"), false)

  defp cancel(%{can: %{cancel: :now}}),
    do: button(true, "ask_cancel", gettext("Cancel the order"), false)

  defp cancel(_may_not), do: nil

  defp button(true, event, label, primary), do: %{event: event, label: label, primary: primary}
  defp button(_may_not, _event, _label, _primary), do: nil

  defp banner(key, tone, icon, title, text, buttons) do
    %{
      key: key,
      tone: tone,
      icon: icon,
      title: title,
      text: text,
      buttons: Enum.filter(buttons, & &1)
    }
  end

  defp joined(sentences), do: sentences |> Enum.filter(& &1) |> Enum.join(" ")

  defp day(at, %{site_id: site_id}), do: at |> TimeZones.at(site_id) |> Localized.date()
end
