# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Hooks.Needs do
  @moduledoc "The variants on sale that are sold out or run low, and open the list of them on the page Stock."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.Need,
    key: "stock_short",
    label: gettext_noop("Stock that runs out"),
    summary: gettext_noop("Variants on sale that are sold out or run low."),
    permissions: ["admin:dashboard:commerce:stock"]

  import Ash.Expr

  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Stock.Shelf

  @page "/admin/dashboard/commerce/stock?stock_filter_tab="

  @impl true
  def lines(%{site_id: site_id} = user) do
    found =
      Shelf
      |> Ash.Query.for_read(Reader.action(site_id, :list, :master_list), %{}, Reader.opts(user))
      |> Ash.aggregate!(
        [
          {:sold_out, :count, query: [filter: expr(live and state == :sold_out)]},
          {:low, :count, query: [filter: expr(live and state == :low)]}
        ],
        Reader.opts(user)
      )

    [
      %{
        id: "sold_out",
        title: gettext("A variant on sale is sold out"),
        count: found.sold_out,
        icon: "box",
        tone: :warn,
        priority: 40,
        link: @page <> "sold_out"
      },
      %{
        id: "low",
        title: gettext("A variant runs low"),
        count: found.low,
        icon: "box",
        tone: :info,
        priority: 60,
        link: @page <> "low"
      }
    ]
  end
end
