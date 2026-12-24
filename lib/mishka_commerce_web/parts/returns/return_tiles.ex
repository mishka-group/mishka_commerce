# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Returns.ReturnTiles do
  @moduledoc "The numbers over the list of returns, why things come back, and the rules buyers read, each from what the page read."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Orders.OrderTiles
  alias MishkaCommerceWeb.Parts.Pay.Words
  alias MishkaCommerceWeb.Parts.Returns.ReturnWords

  attr(:counts, :map, required: true, doc: "`MishkaCommerce.Returns.ReturnList.counts/1`")
  attr(:lately, :map, required: true, doc: "`MishkaCommerce.Returns.ReturnList.lately/1`")

  @doc "The row of tiles."
  @spec tiles(map()) :: Phoenix.LiveView.Rendered.t()
  def tiles(assigns) do
    assigns = assign(assigns, :cards, cards(assigns.counts, assigns.lately))

    ~H"""
    <Components.head_cards cards={@cards} testid="commerce-returns-stats" />
    """
  end

  defp cards(counts, lately) do
    [
      %{
        label: gettext("Wait for your answer"),
        value: Localized.number(counts["asked"]),
        note: oldest(counts["oldest"]),
        icon: "undo",
        tone: if(counts["asked"] > 0, do: :warn, else: :ok),
        testid: "commerce-returns-stat-asked"
      },
      %{
        label: gettext("On the way back"),
        value: Localized.number(counts["on_way"]),
        note: gettext("approved, and not with you yet"),
        icon: "truck",
        tone: :info,
        testid: "commerce-returns-stat-on-way"
      },
      %{
        label: gettext("Came back in 30 days"),
        value: Localized.number(lately.count),
        note: share(lately.share),
        icon: "box",
        tone: :mute,
        testid: "commerce-returns-stat-count"
      },
      %{
        label: gettext("Given back in 30 days"),
        value: OrderTiles.said(lately.back),
        note: gettext("returns and other refunds"),
        icon: "back",
        tone: :mute,
        testid: "commerce-returns-stat-back"
      }
    ]
  end

  defp oldest(nil), do: gettext("nobody waits")
  defp oldest(at), do: gettext("the oldest asked {$ago}", ago: Localized.ago(at))

  defp share(nil), do: gettext("no order in that time")
  defp share(share), do: gettext("{$percent} of the orders", percent: Words.percent(share))

  attr(:lately, :map, required: true)

  @doc "Why things came back in the last 30 days, as bars, with a tip for what comes up most."
  @spec reasons(map()) :: Phoenix.LiveView.Rendered.t()
  def reasons(assigns) do
    assigns =
      assign(assigns,
        rows:
          for reason <- assigns.lately.reasons do
            %{
              label: ReturnWords.translated(reason.label),
              value: reason.count,
              shown:
                gettext(".input {$count :number}\n{{{$count}, {$percent}}}",
                  count: reason.count,
                  percent: Words.percent(reason.share)
                )
            }
          end,
        tip: ReturnWords.tip(assigns.lately.reasons)
      )

    ~H"""
    <Components.card
      title={gettext("Why things come back")}
      sub={gettext("The last 30 days, {$returns}.", returns: ReturnWords.returns(@lately.count))}
      testid="commerce-returns-reasons"
    >
      <Components.bars :if={@rows != []} rows={@rows} testid="commerce-returns-reason-bars" />
      <p :if={@rows == []} class="m-0 text-[12.5px] font-medium text-[#6f6d68]">
        {gettext("Nothing came back.")}
      </p>
      <p :if={@tip} class="mt-3 mb-0 text-xs font-semibold text-[#8a5a00]">{@tip}</p>
    </Components.card>
    """
  end

  attr(:rules, :map, required: true, doc: "`MishkaCommerce.Returns.RulesForm.now/1`")
  slot(:tools)

  @doc "The rules as buyers read them."
  @spec rules(map()) :: Phoenix.LiveView.Rendered.t()
  def rules(assigns) do
    ~H"""
    <Components.card title={gettext("The rules buyers see")} testid="commerce-returns-rules">
      <:tools>{render_slot(@tools)}</:tools>
      <Components.facts lines>
        <:fact label={gettext("Days to ask")}>{days(@rules.days)}</:fact>
        <:fact label={gettext("Postage back")}>
          {if @rules.buyer_pays,
            do: gettext("The buyer pays, unless you are at fault"),
            else: gettext("The store pays")}
        </:fact>
        <:fact label={gettext("Back on the shelf")}>
          {if @rules.restock, do: gettext("By itself"), else: gettext("You decide each time")}
        </:fact>
        <:fact label={gettext("A yes without you")}>
          {if @rules.approve, do: gettext("Yes, inside the days"), else: gettext("No, you answer")}
        </:fact>
        <:fact label={gettext("The buyer gets")}>
          {if @rules.credit,
            do: gettext("Money, another one or store credit"),
            else: gettext("Money or another one")}
        </:fact>
      </Components.facts>
    </Components.card>
    """
  end

  defp days(0), do: gettext("None: the store takes nothing back")

  defp days(days) do
    gettext(".input {$count :number}\n.match $count\none {{{$count} day}}\n* {{{$count} days}}",
      count: days
    )
  end
end
