# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.IoButton do
  @moduledoc """
  The button of every list that opens the one form for taking rows out and bringing rows in (#18):

      <IoButton.button what="orders" />

  A press sends the page `"commerce_io"` with `%{"what" => "orders"}`, for the form's own shell to open,
  or runs `open` when the page gives a `Phoenix.LiveView.JS`. `only: :export` is for a list no row is
  brought into.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Components
  alias Phoenix.LiveView.JS

  attr(:what, :string, required: true, doc: "the list, such as `orders`")
  attr(:only, :atom, default: nil, values: [nil, :export])
  attr(:open, JS, default: nil)

  @spec button(map()) :: Phoenix.LiveView.Rendered.t()
  def button(assigns) do
    ~H"""
    <Components.action_button
      icon="swap"
      phx-click={@open || JS.push("commerce_io", value: %{what: @what})}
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
