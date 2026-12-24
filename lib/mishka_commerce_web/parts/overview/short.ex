# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Short do
  @moduledoc ~S("Stock watch": the variants on sale that are sold out or low, what is gone first, with how long the rest lasts.)

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Numbers.Cards
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Overview.Frame
  alias MishkaCommerceWeb.Parts.Stock.Words

  @page "/admin/dashboard/commerce/stock"

  @doc false
  @spec load(map(), map(), map()) :: map() | :failed
  def load(user, _config, _context), do: Frame.read(Cards, :short, [user])

  @doc "Draws a line for each variant."
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    assigns = assign(assigns, :page, @page)

    ~H"""
    <Frame.card
      widget={@widget}
      data={@data}
      icon="box"
      tone={:warn}
      sub={sub(@data)}
      empty={
        if(match?(%{count: 0}, @data), do: gettext("Every variant on sale has enough in stock."))
      }
      more={gettext("Stock")}
      to={@page}
    >
      <ul class="m-0 flex list-none flex-col gap-2.5 p-0">
        <li :for={shelf <- @data.rows} class="flex items-center gap-2.5">
          <Components.swatch look={shelf.look} size={32} />
          <span class="min-w-0 flex-1">
            <span class="block truncate text-[12.5px] font-bold text-[#17161a]">
              <bdi>{Words.product(shelf)}</bdi>
            </span>
            <span class="block truncate text-[11px] font-medium text-[#6f6d68]">
              <bdi>{Words.kind_of(shelf)}</bdi> · {left(shelf)}
            </span>
          </span>
          <Components.state_pill kind={:stock} state={shelf.state} />
        </li>
      </ul>
    </Frame.card>
    """
  end

  defp sub(%{count: count}) when count > 0,
    do: gettext("{$variants} to look at", variants: Words.variants(count))

  defp sub(_none), do: nil

  defp left(%{state: :sold_out} = shelf), do: shelf |> Words.lasts() |> elem(0)

  defp left(shelf) do
    gettext("{$units} left, {$lasts}",
      units: Words.units(shelf.to_sell),
      lasts: shelf |> Words.lasts() |> elem(0)
    )
  end
end
