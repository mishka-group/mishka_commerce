# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Searches do
  @moduledoc ~S("What buyers search for": the words typed most in the shop in the last 30 days, and those that found nothing.)

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Numbers.Cards
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Parts.Overview.Frame

  @doc false
  @spec load(map(), map(), map()) :: [map()] | :failed
  def load(user, _config, _context), do: Frame.read(Cards, :searches, [user])

  @doc "Draws a line for each word."
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <Frame.card
      widget={@widget}
      data={@data}
      icon="search"
      tone={:blue}
      sub={Frame.month()}
      empty={if(@data == [], do: gettext("Nobody searched in the shop yet."))}
      more={gettext("Storefront")}
      to="/admin/dashboard/commerce/storefront"
    >
      <ul class="m-0 flex list-none flex-col gap-2.5 p-0">
        <li :for={row <- @data} class="flex items-center gap-3">
          <span class="min-w-0 flex-1 truncate text-[12.5px] font-bold text-[#17161a]">
            <bdi>{row.term}</bdi>
          </span>
          <Components.pill
            :if={row.found == 0}
            entry={Design.pill(:bad, gettext("found nothing"))}
          />
          <span class={["text-[12.5px] font-semibold text-[#17161a]", Components.space_font()]}>
            {Localized.number(row.count)}<span class="sr-only">{gettext("searches")}</span>
          </span>
        </li>
      </ul>
    </Frame.card>
    """
  end
end
