# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Stores do
  @moduledoc """
  "Your stores", for a master on All stores: what each one sold in the last 30 days, those with the most orders first. A store
  that sells in two currencies has a line for each.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Numbers
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Orders.OrderWords
  alias MishkaCommerceWeb.Parts.Overview.Frame
  alias MishkaCommerceWeb.Shared.StoreName

  @doc false
  @spec load(map(), map(), map()) :: [map()] | :failed
  def load(user, _config, _context), do: Frame.read(Numbers, :stores, [user, "month"])

  @doc "Draws a tile for each store."
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <Frame.card
      widget={@widget}
      data={@data}
      icon="store"
      sub={Frame.month()}
      empty={if(@data == [], do: gettext("No store sold anything in these days."))}
    >
      <ul class="m-0 grid list-none grid-cols-[repeat(auto-fit,minmax(200px,1fr))] gap-3 p-0">
        <li
          :for={store <- @data}
          class="min-w-0 rounded-xl border border-[#ecebe6] px-4 py-3"
          data-testid="commerce-overview-store"
        >
          <Components.store_label name={StoreName.of(store.site_id)} />
          <div :for={totals <- store.totals} class="mt-1.5">
            <span class={["block text-lg font-semibold text-[#17161a]", Components.space_font()]}>
              {Frame.shown(totals.sales)}
            </span>
            <span class="block text-[11.5px] font-medium text-[#6f6d68]">
              {OrderWords.orders(totals.orders)}
            </span>
          </div>
        </li>
      </ul>
    </Frame.card>
    """
  end
end
