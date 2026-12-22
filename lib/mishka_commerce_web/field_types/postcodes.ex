# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.Postcodes do
  @moduledoc """
  A list of postcodes, typed in one box with a comma between them. The field is a list of texts, and the resource parts and
  tidies them (`MishkaCommerce.Delivery.Changes.TidyPostcodes`), so what stands in the box stays as it was typed.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component

  @impl true
  def render(assigns, _field) do
    assigns = assign(assigns, :text, assigns.value |> List.wrap() |> Enum.join(", "))

    ~H"""
    <MishkaGervaz.Helpers.dynamic_component
      module={@module}
      function={:textarea}
      id={@id}
      name={@name}
      value={@text}
      placeholder={@placeholder}
      disabled={@disabled}
      phx_debounce={@phx_debounce}
      rows={3}
    />
    """
  end

  @impl true
  def parse_params(typed, _config) when is_binary(typed),
    do: if(String.trim(typed) == "", do: [], else: [typed])

  def parse_params(codes, _config) when is_list(codes), do: Enum.filter(codes, &is_binary/1)
  def parse_params(_nothing, _config), do: []

  @impl true
  def validate(value, _config), do: {:ok, value}

  @impl true
  def default_ui, do: %{type: :textarea}
end
