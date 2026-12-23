# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.IconPick do
  @moduledoc """
  An icon in a gervaz form, as pictures to press: "Automatic", those offered first, and a search of the core's icon
  library (`MishkaCommerce.Catalogue.Looks`). The field is the icon's name, or nothing.

      field :icon, MishkaCommerceWeb.FieldTypes.IconPick

  A name that cannot be drawn is not taken.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component

  alias MishkaCommerce.Catalogue.Looks
  alias MishkaCommerceWeb.FieldTypes.IconPick.Library
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.Held

  @impl true
  def render(assigns, _field) do
    assigns = assign(assigns, :chosen, Held.chosen(assigns.state))

    ~H"""
    <.live_component
      module={Library}
      id={@id}
      name={@name}
      value={@value}
      usual={@chosen.usual}
      offered={@chosen.offered}
      disabled={@disabled}
    />
    """
  end

  @impl true
  def parse_params(value, _config), do: if(Looks.icon?(value), do: value)

  @impl true
  def default_ui, do: %{type: :icon}
end
