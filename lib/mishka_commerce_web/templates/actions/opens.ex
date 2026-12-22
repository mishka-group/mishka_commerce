# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Actions.Opens do
  @moduledoc """
  A row's button that opens a form of the page (`MishkaCommerceWeb.Shared.FormWindow`) for that row, such as "Set the
  rate" of a currency:

      action :rate do
        type MishkaCommerceWeb.Templates.Actions.Opens
        event "currency_rate"
        payload fn currency -> %{id: currency.id, window: "commerce-languages-rate"} end

        ui do
          label fn -> dgettext("mishka_gervaz", "Set the rate") end
          icon "edit"
        end
      end

  The window opens in the browser, from the button, so the keyboard goes into it and comes back to this button when it
  closes. A window opened from the page's process (`FormWindow.show/3`) has no button to go back to. The page is
  still told, as `{:row_action, "currency_rate", %{"id" => _, "window" => _}}`, for what it keeps of the row.
  """

  @behaviour MishkaGervaz.Table.Behaviours.ActionType
  use Phoenix.Component

  import MishkaGervaz.Helpers, only: [action_label: 1, dynamic_component: 1, maybe_assign: 3]

  alias MishkaCommerceWeb.Shared.FormWindow
  alias Phoenix.LiveView.JS

  @impl true
  def render(_assigns, action, record, ui, target) do
    %{id: id, window: window} = payload = action.payload.(record)
    event = action[:event] || to_string(action.name)
    told = JS.push("custom_event", target: target, value: values(event, payload))

    assigns =
      %{__changed__: %{}}
      |> assign(
        module: ui,
        function: :button,
        id: "#{window}-of-#{id}",
        label: action_label(action),
        phx_click: JS.concat(told, FormWindow.open(window, record_id: id)),
        data_opens: window
      )
      |> maybe_assign(:icon, action[:ui][:icon])
      |> maybe_assign(:class, action[:ui][:class])

    ~H"""
    <.dynamic_component {assigns} />
    """
  end

  defp values(event, payload), do: %{event: event, values: Jason.encode!(payload)}
end
