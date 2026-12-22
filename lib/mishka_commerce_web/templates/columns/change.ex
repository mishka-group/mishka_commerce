# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Columns.Change do
  @moduledoc """
  What a line of a ledger adds or takes, green or red with its sign, and when under it. The value is the
  amount (`MishkaCommerce.Money`); `extra at:` names the moment.
  """

  @behaviour MishkaGervaz.Table.Behaviours.ColumnType
  use Phoenix.Component

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Money
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Columns.Extra

  @impl true
  def render(%Money{minor: minor} = money, column, record, _ui) do
    at = Extra.read(column, :at, record)

    assigns = %{
      __changed__: nil,
      added?: minor > 0,
      shown: Money.format(%{money | minor: abs(minor)}),
      ago: Localized.ago(at),
      full: Localized.datetime(at)
    }

    ~H"""
    <span class={[
      "block text-[13px] font-semibold whitespace-nowrap",
      Components.space_font(),
      (@added? && "text-[#177a53]") || "text-[#a23a52]"
    ]}>
      {(@added? && "+") || "−"} {@shown}
    </span>
    <span
      title={@full}
      class={["block text-[10.5px] whitespace-nowrap text-[#6f6d68]", Components.mono_font()]}
    >
      {@ago}
    </span>
    """
  end
end
