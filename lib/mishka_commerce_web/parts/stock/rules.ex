# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Stock.Rules do
  @moduledoc """
  "Rules of the stock": two of the store's switches (`MishkaCommerce.Stock.Area.settings/0`), the same as on Settings,
  and what the shop does by itself in words. Only whoever may change the settings turns one.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Settings
  alias MishkaCommerceWeb.Components

  @low "commerce.stock.low_email"
  @hide "commerce.stock.hide_sold_out"
  @settings ["admin:dashboard:commerce:settings"]

  @doc "The two switches as `user` sees them."
  @spec read(map()) :: map()
  def read(%{site_id: nil}) do
    reason = gettext("Each store has its own. Open one store to change it.")
    %{low?: true, hide?: false, minutes: nil, locked: reason}
  end

  def read(%{site_id: site_id} = user) do
    %{
      low?: Settings.get(@low, site_id),
      hide?: Settings.get(@hide, site_id),
      minutes: Settings.get("commerce.stock.hold_minutes", site_id),
      locked:
        if(!may?(user), do: gettext("Whoever keeps the settings of the store changes this."))
    }
  end

  defp may?(user), do: AccessPermissions.match?(user, %{}, permissions: @settings)

  @doc "Turns the switch `rule` the other way, and says what it does now."
  @spec turn(map(), String.t()) :: {:ok, String.t()} | :error
  def turn(%{site_id: site_id} = user, rule)
      when is_binary(site_id) and rule in ["low", "hide"] do
    key = if rule == "low", do: @low, else: @hide
    on? = not Settings.get(key, site_id)

    with true <- may?(user),
         {:ok, _saved} <- Settings.put(user, key, on?, site_id) do
      {:ok, said(rule, on?)}
    else
      _refused -> :error
    end
  end

  def turn(_user, _rule), do: :error

  defp said("low", true), do: gettext("The team is told when a variant runs low.")
  defp said("low", false), do: gettext("No more notices about low stock.")

  defp said("hide", true),
    do: gettext("A product with nothing left will leave the site by itself.")

  defp said("hide", false),
    do: gettext("Sold out products stay on the site and show \"Sold out\".")

  attr(:rules, :map, required: true, doc: "what `read/1` gave")

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <Components.card title={gettext("Rules of the stock")} testid="commerce-stock-rules">
      <Components.toggle_row
        first
        on={@rules.low?}
        title={gettext("Warn the team when stock runs low")}
        help={
          gettext(
            "Through the notification centre of the CMS, for every variant that goes under its number. The same switch as on Settings."
          )
        }
        locked={is_binary(@rules.locked)}
        reason={@rules.locked}
        phx-click="stock_rule"
        phx-value-rule="low"
        testid="commerce-stock-rule-low"
      />
      <Components.toggle_row
        first
        on={@rules.hide?}
        title={gettext("Hide a product that is sold out")}
        help={
          gettext(
            "When every variant is at 0 the site hides the product and shows it again when stock arrives. Its status stays Live, and the list here says \"off the site: sold out\"."
          )
        }
        locked={is_binary(@rules.locked)}
        reason={@rules.locked}
        phx-click="stock_rule"
        phx-value-rule="hide"
        testid="commerce-stock-rule-hide"
      />
      <div class="mt-1.5 border-t border-[#f0efea] pt-1">
        <Components.facts lines>
          <:fact label={gettext("When a variant is sold out")}>
            {gettext("As its product says: stop, pre-order or email")}
          </:fact>
          <:fact label={gettext("An order holds its units")}>
            {gettext("From the checkout until it ships")}
          </:fact>
          <:fact :if={@rules.minutes} label={gettext("A checkout nobody finishes")}>
            {gettext(
              ".input {$count :number}\n.match $count\none {{Gives them back after {$count} minute}}\n* {{Gives them back after {$count} minutes}}",
              count: @rules.minutes
            )}
          </:fact>
        </Components.facts>
      </div>
    </Components.card>
    """
  end
end
