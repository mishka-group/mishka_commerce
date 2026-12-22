# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.Whole do
  @moduledoc """
  A whole number in a gervaz form, typed as people write one: "1,250", "1 250" or "١٢٥٠"
  (`MishkaCommerce.Helpers.TypedNumber`). It is used in place of gervaz's `:number` with the same options:

      field :units, MishkaCommerceWeb.FieldTypes.Whole do
        required true
        min 1
        max 99_999
      end

  A text that is no whole number, or one outside `min` and `max`, stays in the box as it was typed, with a sentence
  under it that says what to type instead. An empty box is no number (`nil`).

  gervaz's own refuses "1,250", and says "is invalid" of "1.5" in a field that is an argument of the action.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.TypedNumber

  @impl true
  def render(assigns, field) do
    assigns =
      assign(assigns, text: text(assigns.value), required: Map.get(field, :required) == true)

    ~H"""
    <MishkaGervaz.Helpers.dynamic_component
      module={@module}
      function={:number_input}
      id={@id}
      name={@name}
      value={@text}
      placeholder={@placeholder}
      disabled={@disabled}
      required={@required}
      type="text"
      min={0}
      phx_debounce={@phx_debounce}
    />
    """
  end

  @impl true
  def parse_params(value, config) do
    case read(value, config) do
      {:ok, number} -> number
      {:error, sentence} -> %{"typed" => typed(value), "problem" => sentence}
    end
  end

  @impl true
  def validate(%{"problem" => sentence}, _config), do: {:error, sentence}
  def validate(value, _config), do: {:ok, value}

  @impl true
  def default_ui, do: %{type: :number}

  @doc """
  The whole number `value` says, typed or already read, held to the `:min` and `:max` of `bounds`, or the sentence that
  says what to type. `{:ok, nil}` for an empty one.
  """
  @spec read(term(), map()) :: {:ok, integer() | nil} | {:error, String.t()}
  def read(value, bounds)
  def read(nil, _bounds), do: {:ok, nil}
  def read(%{"typed" => typed}, bounds) when is_binary(typed), do: read(typed, bounds)
  def read(number, bounds) when is_integer(number), do: within(number, bounds)

  def read(text, bounds) when is_binary(text) do
    if String.valid?(text) and String.trim(text) == "",
      do: {:ok, nil},
      else: text |> TypedNumber.read(decimals: 0) |> counted(bounds)
  end

  def read(_hostile, bounds), do: {:error, sentence(bounds)}

  defp counted({:ok, number}, bounds), do: number |> Decimal.to_integer() |> within(bounds)
  defp counted({:error, _unreadable}, bounds), do: {:error, sentence(bounds)}

  defp within(number, bounds) do
    if number >= (bounds[:min] || number) and number <= (bounds[:max] || number),
      do: {:ok, number},
      else: {:error, sentence(bounds)}
  end

  @doc "What to type: \"Type a whole number from 0 to 99,999.\""
  @spec sentence(map()) :: String.t()
  def sentence(%{min: least, max: most}) when is_integer(least) and is_integer(most) do
    gettext("Type a whole number from {$least} to {$most}.",
      least: Localized.number(least),
      most: Localized.number(most)
    )
  end

  def sentence(%{min: least}) when is_integer(least),
    do: gettext("Type a whole number, {$least} or more.", least: Localized.number(least))

  def sentence(_unbound), do: gettext("Type a whole number, such as 12.")

  defp text(%{"typed" => typed}) when is_binary(typed), do: typed
  defp text(value) when is_binary(value) or is_integer(value), do: to_string(value)
  defp text(_none), do: nil

  defp typed(value) when is_binary(value), do: value
  defp typed(%{"typed" => typed}) when is_binary(typed), do: typed
  defp typed(number) when is_integer(number), do: to_string(number)
  defp typed(_hostile), do: ""
end
