# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.IoButton do
  @moduledoc """
  The button of every list that opens the one form for taking rows out and bringing rows in (#18):

      <IoButton.button what="orders" />

  A press opens the page's `MishkaCommerceWeb.Shared.IoForm.window/1` of the same `what`. `only: :export`
  is for a list no row is brought into.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Shared.IoForm

  attr(:what, :string, required: true, doc: "the list, such as `orders`")
  attr(:only, :atom, default: nil, values: [nil, :export])

  @spec button(map()) :: Phoenix.LiveView.Rendered.t()
  def button(assigns) do
    ~H"""
    <Components.action_button
      icon="swap"
      phx-click={IoForm.open(@what)}
      aria-haspopup="dialog"
      data-testid={"commerce-#{@what}-io"}
    >
      {words(@only)}
    </Components.action_button>
    """
  end

  defp words(:export), do: gettext("Export")
  defp words(nil), do: gettext("Import / Export")
end
