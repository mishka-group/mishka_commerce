# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.Listed do
  @moduledoc """
  A few short words on one line with a comma between them, such as the choices of a custom field: "Oat, Moss, Ink". The value is a
  list of texts, each once.

      field :choices, MishkaCommerceWeb.FieldTypes.Listed

  The comma of any script does, and so does a new line, so a list pasted from a sheet is read as it is.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component

  alias MishkaCommerceWeb.UIAdapter

  @between ~r/[,،、,;؛\n]/u

  @impl true
  def render(assigns, _field) do
    assigns = assign(assigns, :text, text(assigns.value))

    ~H"""
    <UIAdapter.text_input
      id={@id}
      name={@name}
      value={@text}
      placeholder={@placeholder}
      maxlength={2_000}
      dir="auto"
      disabled={@disabled}
      phx_debounce={400}
    />
    """
  end

  defp text(words) when is_list(words), do: Enum.join(words, ", ")
  defp text(typed) when is_binary(typed), do: typed
  defp text(_nothing), do: nil

  @impl true
  def parse_params(typed, _config) when is_binary(typed) do
    typed
    |> String.split(@between)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
  end

  def parse_params(words, _config) when is_list(words), do: words
  def parse_params(_nothing, _config), do: []

  @impl true
  def validate(words, _config), do: {:ok, words}

  @impl true
  def default_ui, do: %{type: :listed}
end
