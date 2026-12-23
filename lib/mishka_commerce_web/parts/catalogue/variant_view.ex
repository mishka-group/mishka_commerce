# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.VariantView do
  @moduledoc """
  One variant in the drawer of the page One product: its stock, its price with what it leaves the store, the parcel, and the
  last changes of its stock.

  The cost is in the row only for a reader who may read it, so another sees no line of it.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Catalogue.Helpers.Stores
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Catalogue.{Margin, StockChanges, VariantRow}
  alias MishkaCommerceWeb.Parts.Stock.Words
  alias MishkaCommerceWeb.Shared.Money
  alias MishkaCommerceWeb.Templates.Gate

  @doc "The drawer's body."
  @spec view(map(), map()) :: Phoenix.LiveView.Rendered.t()
  def view(record, %{current_user: user}) do
    record = Gate.open(record)

    assigns = %{
      __changed__: nil,
      user: user,
      variant: record,
      listed: record.listed,
      cost: Stores.money(record.cost_minor, record.listed.currency),
      margin: Margin.of(record.listed.price, record.cost_minor)
    }

    ~H"""
    <div class="flex flex-col gap-3" data-testid="commerce-variant-view">
      <Components.swatch look={@listed.look} size={64} class="rounded-[14px]!" />
      <Components.drawer_section title={gettext("Stock")}>
        <Components.facts>
          <:fact label={gettext("To sell")}>{VariantRow.stock(@variant).title}</:fact>
          <:fact label={gettext("On the shelf")}>{VariantRow.on_shelf(@variant)}</:fact>
          <:fact label={gettext("Held by open orders")}>{VariantRow.held(@variant)}</:fact>
          <:fact label={gettext("On its way")}>{VariantRow.coming(@variant)}</:fact>
          <:fact :if={@variant.low_from} label={gettext("Low from")}>
            {Words.units(@variant.low_from)}
          </:fact>
          <:fact label={gettext("Buyers wait")}>{Localized.number(@listed.waiting)}</:fact>
        </Components.facts>
      </Components.drawer_section>

      <Components.drawer_section title={gettext("Price and cost")}>
        <Components.facts>
          <:fact label={gettext("Price")}>
            {Money.words(@listed.price) || gettext("no price yet")}
          </:fact>
          <:fact label={gettext("Price before")}>{Money.words(@listed.before) || "–"}</:fact>
          <:fact :if={@cost} label={gettext("What it costs you")}>{Money.words(@cost)}</:fact>
          <:fact :if={@margin} label={gettext("Left for the store")}>
            {Margin.words(@margin)}
          </:fact>
        </Components.facts>
      </Components.drawer_section>

      <Components.drawer_section title={gettext("For the parcel")}>
        <Components.facts>
          <:fact label={gettext("Weight")}>
            {(@variant.weight_grams && Margin.weight(@variant.weight_grams, @listed.weight_unit)) ||
              gettext("not set")}
          </:fact>
          <:fact label={gettext("Barcode")}>{@variant.barcode || gettext("none")}</:fact>
        </Components.facts>
      </Components.drawer_section>

      <Components.drawer_section title={gettext("Latest changes of stock")}>
        <.live_component
          module={StockChanges}
          id={"commerce-variant-changes-#{@variant.id}"}
          variant={@variant}
          current_user={@user}
        />
      </Components.drawer_section>
    </div>
    """
  end
end
