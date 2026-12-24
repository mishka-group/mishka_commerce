# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Hooks.Needs do
  @moduledoc "The pages of the shop on which a buyer misses what they need to buy: a line that leads to the page Storefront, for one store."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.Need,
    key: "pages_incomplete",
    label: gettext_noop("Pages a buyer cannot buy on"),
    summary: gettext_noop("Says when a page of the shop has no button to buy or to pay."),
    permissions: ["admin:dashboard:commerce:storefront"]

  alias MishkaCommerce.Storefront.Pages

  @impl true
  def lines(%{site_id: nil}), do: []

  def lines(%{site_id: site_id}) do
    pages = Pages.incomplete(site_id)

    [
      %{
        id: "pages",
        title: gettext("A page of your shop misses what a buyer needs"),
        count: length(pages),
        detail: pages |> List.first() |> detail(),
        icon: "alert",
        tone: :bad,
        priority: 12,
        link: "/admin/dashboard/commerce/storefront"
      }
    ]
  end

  defp detail(nil), do: nil
  defp detail(page), do: Pages.lacks(page)
end
