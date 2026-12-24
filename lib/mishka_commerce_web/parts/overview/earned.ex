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

  alias MishkaCommerce.{Amount, Numbers}
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Overview.Frame

  @doc false
  @spec load(map(), map(), map()) :: map() | :failed
  def load(user, _config, _context), do: Frame.read(Numbers, :span, [user, "month"])

  @doc "Draws the steps from the products to what the orders came to, for each currency."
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
        <dl class="m-0 grid auto-cols-fr grid-flow-col gap-3 max-[640px]:gap-1.5">
          <div :for={bar <- bars(till)} class="flex min-w-0 flex-col">
            <dt class="order-2 mt-2 text-center text-[11.5px] font-bold text-[#17161a]">
              {bar.label}
            </dt>
            <dd class="relative m-0 h-[132px]">
              <span
                aria-hidden="true"
                class={["absolute inset-x-0 min-h-[3px] rounded-[5px]", bar.look]}
                style={"bottom: #{bar.from}%; height: #{bar.to - bar.from}%"}
              ></span>
              <span
                class={[
                  "absolute inset-x-0 text-center text-[11px] font-bold text-[#17161a]",
                  Components.space_font()
                ]}
                style={"bottom: calc(#{bar.to}% + 3px)"}
              >
                {bar.shown}
              </span>
            </dd>
          </div>
        </dl>
        <div class="mt-4">
          <Components.facts lines>
            <:fact label={gettext("Paid by buyers")}><Components.money money={till.came} /></:fact>
            <:fact label={gettext("Given back")}><Components.money money={till.refunds} /></:fact>
            <:fact label={gettext("Sales")}><Components.money money={till.sales} /></:fact>
            <:fact label={gettext("Tax in the orders")}>
              <Components.money money={till.tax_total} />
            </:fact>
          </Components.facts>
        </div>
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
        added: added
      })
    end
  end

  defp tills(_failed), do: []

  defp bars(till) do
    goods = {gettext("Products"), till.items, "bg-[#2a282f]"}
    less = {gettext("Discounts"), Money.mult!(till.discount, -1), "bg-[#eda3b3]"}
    sent = {gettext("Delivery"), till.delivery_price, "bg-[#e9c37e]"}

    tax =
      if Money.positive?(till.added),
        do: [{gettext("Tax on top"), till.added, "bg-[#a9b9e8]"}],
        else: []

    steps = [goods, less, sent | tax]

    tops =
      Enum.scan(steps, Money.new!(till.currency, 0), fn {_label, step, _look}, sum ->
        Money.add!(sum, step)
      end)

    top = Enum.max_by([till.total | tops], & &1.amount, Decimal)

    drawn =
      for {{label, step, look}, sum} <- Enum.zip(steps, tops) do
        [from, to] = Enum.sort([height(Money.sub!(sum, step), top), height(sum, top)])
        %{label: label, look: look, shown: Amount.words(step), from: from, to: to}
      end

    drawn ++
      [
        %{
          label: gettext("The orders came to"),
          look: "bg-[#1f9d6b]",
          shown: Amount.words(till.total),
          from: 0,
          to: height(till.total, top)
        }
      ]
  end

  defp height(amount, top), do: round(Frame.share(amount, top) * 0.86)
end
