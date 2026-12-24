# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Places do
  @moduledoc ~S("Where the parcels go": the countries with the most orders sold in the last 30 days.)

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Numbers
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Orders.OrderWords
  alias MishkaCommerceWeb.Parts.Overview.Frame

  @doc false
  @spec load(map(), map(), map()) :: map() | :failed
  def load(user, _config, _context), do: Frame.read(Numbers, :places, [user, "month"])

  @doc "Draws a bar for each country."
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    assigns = assign(assigns, rows: rows(assigns.data), others: others(assigns.data))

    ~H"""
    <Frame.card
      widget={@widget}
      data={@data}
      icon="globe"
      tone={:blue}
      sub={Frame.month()}
      empty={if(@rows == [], do: gettext("No order was sold in these days."))}
    >
      <Components.bars rows={@rows} />
      <p :if={@others > 0} class="mt-3 mb-0 text-[12px] font-medium text-[#6f6d68]">
        {gettext(
          ".input {$count :number}\n.match $count\none {{And {$count} more country}}\n* {{And {$count} more countries}}",
          count: @others
        )}
      </p>
    </Frame.card>
    """
  end

  defp rows(%{rows: rows, all: all}) do
    for %{country: country, orders: orders} <- rows do
      %{
        label: OrderWords.country(country) || gettext("Picked up, or with no address"),
        value: orders,
        shown: Localized.number(orders),
        note: orders |> Numbers.percent(all) |> Frame.percent()
      }
    end
  end

  defp rows(_failed), do: []

  defp others(%{rows: rows, places: places}), do: places - length(rows)
  defp others(_failed), do: 0
end
