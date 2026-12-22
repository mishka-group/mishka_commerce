# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Actions.Switch do
  @moduledoc """
  A row's own switch, such as a rule, a way to pay or a plugin turned on and off:

      action :switch, type: MishkaCommerceWeb.Templates.Actions.Switch do
        payload &MishkaCommerceWeb.Rule.Table.switch/1
      end

  `payload` gives `%{id: _, on: true, label: "Low stock mail"}`, with `locked: "why"` for one that
  cannot be turned. A press reaches the page as `{:row_action, "switch", %{"id" => _, "on" => false}}`: the
  way it goes to, so two people pressing at once do not undo each other. It has an `id`, so a row that is read again
  (`MishkaGervaz.Table.Web.Live.touch/3`) keeps its switch, and the keyboard stays on it.
  """

  @behaviour MishkaGervaz.Table.Behaviours.ActionType
  use Phoenix.Component

  alias MishkaCommerceWeb.Components
  alias Phoenix.LiveView.JS

  @impl true
  def render(_assigns, action, record, _ui, target) do
    switch = action.payload.(record)

    event = action[:event] || to_string(action.name)

    values = %{
      event: event,
      values: Jason.encode!(%{id: switch.id, on: not switch.on})
    }

    assigns = %{
      __changed__: nil,
      switch: switch,
      id: "commerce-#{event}-#{switch.id}",
      press: JS.push("custom_event", value: values, target: target)
    }

    ~H"""
    <Components.toggle
      id={@id}
      on={@switch.on}
      label={@switch.label}
      locked={is_binary(@switch[:locked])}
      reason={@switch[:locked]}
      phx-click={@press}
    />
    """
  end
end
