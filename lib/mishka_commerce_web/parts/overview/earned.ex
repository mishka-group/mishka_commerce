# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Earned do
  @moduledoc """
  "Where the money goes": what the orders sold in the last 30 days came to, line by line as on their bills, and what moved in and
  out in the same days. Fees, the cost of the parcels and of the goods are in no row yet, so nothing here says what the store keeps
  of it.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Numbers
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Overview.Frame

  @doc false
  @spec load(map(), map(), map()) :: map() | :failed
  def load(user, _config, _context), do: Frame.read(Numbers, :span, [user, "month"])

  @doc "Draws the lines of each currency."
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    assigns = assign(assigns, :tills, tills(assigns.data))

    ~H"""
    <Frame.card
      widget={@widget}
      data={@data}
      icon="coin"
      tone={:ok}
      sub={gettext("The last 30 days. Fees and costs are not counted yet.")}
      empty={if(@tills == [], do: gettext("No order was sold in these days."))}
    >
      <div
        :for={till <- @tills}
        class="mt-4 first:mt-0"
        data-testid={"commerce-overview-money-#{till.currency}"}
      >
        <h3 :if={length(@tills) > 1} class="m-0 mb-2 text-[12px] font-bold text-[#6f6d68]">
          {till.currency}
        </h3>
        <dl class="m-0 grid grid-cols-2 gap-x-8 gap-y-0 max-[980px]:grid-cols-1">
          <div class="min-w-0">
            <.line label={gettext("Products")} amount={till.items} top={till.top} />
            <.line label={gettext("Discounts")} amount={till.discount} top={till.top} less />
            <.line label={gettext("Delivery")} amount={till.delivery_price} top={till.top} />
            <.line :if={till.added} label={gettext("Tax on top")} amount={till.added} top={till.top} />
            <.line label={gettext("The orders came to")} amount={till.total} top={till.top} strong />
          </div>
          <div class="min-w-0">
            <.line label={gettext("Paid by buyers")} amount={till.came} top={till.top} />
            <.line label={gettext("Given back")} amount={till.refunds} top={till.top} less />
            <.line label={gettext("Sales")} amount={till.sales} top={till.top} strong />
            <.line label={gettext("Tax in the orders")} amount={till.tax_total} top={till.top} />
          </div>
        </dl>
      </div>
    </Frame.card>
    """
  end

  defp tills(%{totals: totals}) do
    for %{currency: _any} = row <- totals, row.orders > 0 or not Money.zero?(row.sales) do
      without = row.items |> Money.sub!(row.discount) |> Money.add!(row.delivery_price)
      added = Money.sub!(row.total, without)
      came = Money.add!(row.sales, row.refunds)

      row
      |> Map.take([
        :currency,
        :items,
        :discount,
        :delivery_price,
        :total,
        :refunds,
        :sales,
        :tax_total
      ])
      |> Map.merge(%{
        came: came,
        added: if(Money.positive?(added), do: added),
        top: Enum.max_by([row.items, row.total, came], & &1.amount, Decimal)
      })
    end
  end

  defp tills(_failed), do: []

  attr(:label, :string, required: true)
  attr(:amount, :any, required: true)
  attr(:top, :any, required: true)
  attr(:less, :boolean, default: false)
  attr(:strong, :boolean, default: false)

  defp line(assigns) do
    ~H"""
    <div class={["py-2", @strong && "border-t border-[#ecebe6]"]}>
      <div class="flex items-baseline justify-between gap-3 text-[12.5px]">
        <dt class={[
          "min-w-0",
          (@strong && "font-bold text-[#17161a]") || "font-medium text-[#5c5a54]"
        ]}>
          {@label}
        </dt>
        <dd class="m-0 whitespace-nowrap">
          <span :if={@less and !Money.zero?(@amount)} class="text-[#6f6d68]">−</span><Components.money
            money={@amount}
            strong={@strong}
          />
        </dd>
      </div>
      <div aria-hidden="true" class="mt-1 h-1.5 overflow-hidden rounded-full bg-[#f2f1ec]">
        <div
          class={[
            "h-full rounded-full",
            (@less && "bg-[#c8546d]") || (@strong && "bg-[#1f9d6b]") || "bg-[#6d69e6]"
          ]}
          style={"width: #{Frame.share(@amount, @top)}%"}
        >
        </div>
      </div>
    </div>
    """
  end
end
