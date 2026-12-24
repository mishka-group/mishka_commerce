# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.Plugged do
  @moduledoc """
  A card of a plugin on the Overview: the part it draws at `commerce:overview:cards` (`MishkaCommerce.Slot`), whose key is the id
  of the card. The part reads what it shows by itself.
  """

  use Phoenix.Component

  alias MishkaCmsCoreWeb.Live.Admin.PageParts
  alias MishkaCommerce.Events
  alias MishkaCommerceWeb.{Components, Slots}

  @doc "Draws it, with its label over it."
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(%{widget: %{id: key}, current_user: user} = assigns) do
    part = Events.overview_cards() |> Slots.parts(user) |> Enum.find(&(&1.key == key))
    assigns = assign(assigns, part: part, context: Slots.context(user))

    ~H"""
    <div :if={@part} class="min-w-0" data-testid={"commerce-overview-card-#{@part.key}"}>
      <Components.card_head title={Slots.label(@part)} icon={@part.icon} class="mb-4" />
      <PageParts.part
        part={@part}
        id={"commerce-overview-#{@part.key}"}
        record={nil}
        context={@context}
      />
    </div>
    """
  end
end
