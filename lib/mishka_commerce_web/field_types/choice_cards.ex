# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.ChoiceCards do
  @moduledoc """
  One choice as cards with a picture: a theme, a way to pay with its logo, a kind of product. Where the cards
  need no picture, gervaz's own `:choice_cards` is enough.

      field :provider, MishkaCommerceWeb.FieldTypes.ChoiceCards do
        options fn state -> MyArea.provider_cards(state) end
      end

  An option is a map of `:value` and `:label`, and any of `:description` (a line of help), `:image` (an
  address), `:icon` (a design icon, drawn where there is no image), `:badge` (a word beside the label) and
  `:disabled`. A value that is no option, or one that cannot be picked, is not taken.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component

  alias MishkaCommerceWeb.FieldTypes.Options

  @impl true
  def render(assigns, field) do
    assigns = assign(assigns, :options, Options.read(field, assigns.state))

    ~H"""
    <MishkaGervaz.Helpers.dynamic_component
      module={@module}
      function={:choice_cards}
      id={@id}
      name={@name}
      value={@value}
      options={@options}
      label_id={@label_id}
      disabled={@disabled}
    />
    """
  end

  @impl true
  def parse_params(value, %{options: options}) do
    Enum.find_value(options, fn option ->
      if to_string(option.value) == text(value) and option[:disabled] != true, do: option.value
    end)
  end

  defp text(value) when is_binary(value) or is_atom(value), do: to_string(value)
  defp text(_hostile), do: nil

  @impl true
  def default_ui, do: %{type: :choice_cards}

  @doc "The label of the chosen card."
  @spec shown(term(), map(), map()) :: String.t() | nil
  def shown(value, field, state) do
    field
    |> Options.read(state)
    |> Enum.find_value(&(to_string(&1.value) == to_string(value) && &1.label))
  end
end
