# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Hooks.Needs do
  @moduledoc """
  The orders somebody has to look at: a buyer's bank asks for the money back, a payment looks risky, or the order is on hold.
  Each line names the order that waits longest, and opens the list with them all.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.Need,
    key: "orders_waiting",
    label: gettext_noop("Orders that wait"),
    summary: gettext_noop("Orders on hold, disputed, or with a payment that looks risky."),
    permissions: ["admin:dashboard:commerce:order"]

  import Ash.Expr

  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Orders.{Order, OrderList}

  @page "/admin/dashboard/commerce/orders?"

  @impl true
  def lines(%{site_id: site_id} = user) do
    found =
      Order
      |> Ash.Query.for_read(Reader.action(site_id, :read, :master_read), %{}, Reader.opts(user))
      |> Ash.aggregate!(
        counted(:disputed, :disputed_first, expr(in_dispute and not test)) ++
          counted(:risky, :risky_first, expr(worrying and not test)) ++
          counted(:held, :held_first, expr(^OrderList.under("on_hold") and not test)),
        Reader.opts(user)
      )

    [
      %{
        id: "disputed",
        title: gettext("A dispute needs your answer"),
        count: found.disputed,
        detail: detail(found.disputed_first, found.disputed),
        icon: "gavel",
        tone: :bad,
        priority: 10,
        link: @page <> "orders_filter_lane=failed"
      },
      %{
        id: "risky",
        title: gettext("A payment looks risky"),
        count: found.risky,
        detail: detail(found.risky_first, found.risky),
        icon: "shield",
        tone: :bad,
        priority: 20,
        link: @page <> "orders_filter_mark=risk"
      },
      %{
        id: "held",
        title: gettext("An order is on hold"),
        count: found.held,
        detail: detail(found.held_first, found.held),
        icon: "pause",
        tone: :warn,
        priority: 30,
        link: @page <> "orders_filter_lane=on_hold"
      }
    ]
  end

  defp counted(name, first, asked) do
    oldest = [filter: asked, sort: [placed_at: :asc]]
    [{name, :count, query: [filter: asked]}, {first, :first, field: :number, query: oldest}]
  end

  defp detail(nil, _count), do: nil
  defp detail(number, 1), do: number

  defp detail(number, count) do
    gettext(
      ".input {$more :number}\n.match $more\none {{{$order} and {$more} more}}\n* {{{$order} and {$more} more}}",
      order: number,
      more: count - 1
    )
  end
end
