# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Actions.Switches do
  @moduledoc """
  A switch of a row for each store the reader sees (`MishkaCommerceWeb.Templates.Actions.Switch` is the one for one store):

      action :switch do
        type MishkaCommerceWeb.Templates.Actions.Switches
        event "plugin_switch"
        payload &MyRow.switches/1
      end

  `payload` gives a list of `%{id: _, site_id: _, name: "Moss", on: true, label: "Loyalty points in Moss", locked: nil}`. A
  press reaches the page as `{:row_action, event, %{"id" => _, "site_id" => _, "on" => false}}`, the way it goes to.
  """

  @behaviour MishkaGervaz.Table.Behaviours.ActionType
  use Phoenix.Component

  alias MishkaCommerceWeb.Components
  alias Phoenix.LiveView.JS

  @impl true
  def render(_assigns, action, record, _ui, target) do
    event = action[:event] || to_string(action.name)

    switches =
      for switch <- action.payload.(record) do
        values = %{
          event: event,
          values: Jason.encode!(%{id: switch.id, site_id: switch.site_id, on: not switch.on})
        }

        Map.merge(switch, %{
          dom: "commerce-#{event}-#{switch.id}-#{switch.site_id}",
          press: JS.push("custom_event", value: values, target: target)
        })
      end

    assigns = %{__changed__: nil, switches: switches}

    ~H"""
    <span class="flex w-full min-w-0 flex-col gap-2">
      <span
        :for={switch <- @switches}
        class="flex min-w-0 items-center gap-2 min-[981px]:justify-end"
      >
        <span class="min-w-0 truncate text-[11.5px] font-semibold text-[#6f6d68]">{switch.name}</span>
        <Components.toggle
          id={switch.dom}
          on={switch.on}
          label={switch.label}
          locked={is_binary(switch[:locked])}
          reason={switch[:locked]}
          phx-click={switch.press}
        />
      </span>
    </span>
    """
  end
end
