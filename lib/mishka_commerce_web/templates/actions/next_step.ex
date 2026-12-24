# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Actions.NextStep do
  @moduledoc """
  The one next thing to do with a row, as its main button: "Pack it", "Mark as sent".

      action :next_step do
        type MishkaCommerceWeb.Templates.Actions.NextStep
        payload &MishkaCommerceWeb.Order.Table.next_step/1
      end

  `payload` gives, from the record, `%{id: _, step: _, label: "Pack it"}`, or nothing when the row
  waits for nobody. A press reaches the page as `{:row_action, "next_step", payload}` without the label.
  """

  @behaviour MishkaGervaz.Table.Behaviours.ActionType
  use Phoenix.Component

  import MishkaGervaz.Helpers, only: [dynamic_component: 1]

  alias MishkaCommerceWeb.Components
  alias MishkaGervaz.Question

  @impl true
  def render(_assigns, action, record, ui, target) do
    case action.payload.(record) do
      %{label: label} = step ->
        button(action, record, ui, target, label, Map.delete(step, :label))

      _nothing ->
        button(nil)
    end
  end

  defp button(action, record, ui, target, label, step) do
    %{__changed__: %{}}
    |> assign(
      module: ui,
      function: :button,
      label: label,
      variant: :default,
      class: [Components.button_class(:small), "border-[#dcdaf7]! bg-[#f2f1fc]! text-[#4f4bcc]!"],
      phx_click: "custom_event",
      phx_value_event: action[:event] || to_string(action.name),
      phx_value_values: Jason.encode!(step),
      phx_target: target
    )
    |> Question.bind(action, record)
    |> button()
  end

  defp button(nil) do
    assigns = %{__changed__: nil}
    ~H""
  end

  defp button(assigns) do
    ~H"""
    <.dynamic_component {assigns} />
    """
  end
end
