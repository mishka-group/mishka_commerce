# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.UIAdapter.SearchBox do
  @moduledoc """
  A search over what a page has at hand already, for a list that is no table: the map of the places on Extend. A list of rows is
  searched by the filter bar of its table.
  """

  use Phoenix.Component

  alias MishkaCommerceWeb.UIAdapter

  attr(:id, :string, required: true)
  attr(:event, :string, required: true, doc: "What the page is sent, with the words as `text`.")
  attr(:value, :string, required: true)
  attr(:label, :string, required: true)
  attr(:placeholder, :string, required: true)

  @doc "The box. It asks as the person types, a moment after the last letter."
  @spec search_box(map()) :: Phoenix.LiveView.Rendered.t()
  def search_box(assigns) do
    ~H"""
    <form id={@id} phx-change={@event} phx-submit={@event}>
      <UIAdapter.text_input
        id={"#{@id}-text"}
        name="text"
        value={@value}
        placeholder={@placeholder}
        aria-label={@label}
        phx_debounce={250}
      />
    </form>
    """
  end
end
