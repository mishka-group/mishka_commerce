# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.Measure do
  @moduledoc """
  A weight or a distance in a gervaz form: typed in the unit the store writes, kept as a whole number.

      field :weight_grams, MishkaCommerceWeb.FieldTypes.Measure do
        options fn state -> Measure.grams(MyBox.unit(state), min: 1, max: 20_000) end
      end

  `options` is a keyword list:

    * `:suffix` - the unit, written after the box
    * `:each` - how much one typed unit is of what is kept: `28.349523125` for ounces kept in grams (1)
    * `:decimals` - how many decimals may be typed (0)
    * `:min` and `:max` - the least and the most, as it is kept

  What is no number stays in the box as it was typed, with a sentence under it.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.TypedNumber
  alias MishkaCommerceWeb.FieldTypes.Options

  @ounce 28.349523125

  @doc "The options of a weight that is kept in grams, for a store that writes grams or ounces."
  @spec grams(:metric | :imperial, keyword()) :: keyword()
  def grams(unit, bounds \\ [])

  def grams(:imperial, bounds),
    do: [suffix: gettext("oz"), each: @ounce, decimals: 1] ++ bounds

  def grams(_metric, bounds), do: [suffix: gettext("g")] ++ bounds

  @doc "The options of a distance, kept in the unit it is typed in."
  @spec distance(:metric | :imperial, keyword()) :: keyword()
  def distance(:imperial, bounds), do: [suffix: gettext("miles")] ++ bounds
  def distance(_metric, bounds), do: [suffix: gettext("km")] ++ bounds

  @impl true
  def render(assigns, field) do
    options = Options.read(field, assigns.state)

    assigns =
      assign(assigns,
        suffix: options[:suffix],
        text: text(assigns.value, options),
        required: Map.get(field, :required) == true
      )

    ~H"""
    <MishkaGervaz.Helpers.dynamic_component
      module={@module}
      function={:money_input}
      id={@id}
      name={@name}
      value={@text}
      currency={@suffix}
      placeholder={@placeholder}
      disabled={@disabled}
      required={@required}
      phx_debounce={@phx_debounce}
    />
    """
  end

  @doc "What stands in the box for a value: the text that was typed, or the number as the reader's language writes it."
  @spec text(term(), keyword()) :: String.t() | nil
  def text(%{"typed" => typed}, _options), do: typed

  def text(kept, options) when is_integer(kept) do
    {decimal, _group} = TypedNumber.marks()

    (kept / (options[:each] || 1))
    |> Float.round(options[:decimals] || 0)
    |> Decimal.from_float()
    |> Decimal.normalize()
    |> Decimal.to_string(:normal)
    |> String.replace(".", decimal)
  end

  def text(typed, _options) when is_binary(typed), do: typed
  def text(_nothing, _options), do: nil

  @impl true
  def parse_params(value, %{options: options}) do
    case read(value, options) do
      {:ok, kept} -> kept
      {:error, sentence} -> %{"typed" => text(value, options), "problem" => sentence}
    end
  end

  @impl true
  def validate(%{"problem" => sentence}, _config), do: {:error, sentence}
  def validate(value, _config), do: {:ok, value}

  @impl true
  def default_ui, do: %{type: :measure}

  @doc "What was typed as it is kept, or the sentence that says what is wrong. Nothing typed is nil."
  @spec read(term(), keyword()) :: {:ok, integer() | nil} | {:error, String.t()}
  def read(%{"typed" => typed}, options), do: read(typed, options)
  def read(kept, options) when is_integer(kept), do: within(kept, options)

  def read(typed, options) when is_binary(typed) do
    case String.trim(typed) do
      "" ->
        {:ok, nil}

      text ->
        case TypedNumber.read(text, decimals: options[:decimals] || 0) do
          {:ok, number} -> number |> kept(options) |> within(options)
          {:error, :too_many_decimals} -> {:error, decimals(options[:decimals] || 0)}
          {:error, _no_number} -> {:error, gettext("Type a number in digits.")}
        end
    end
  end

  def read(_nothing, _options), do: {:ok, nil}

  defp kept(number, options),
    do: number |> Decimal.to_float() |> Kernel.*(options[:each] || 1) |> round()

  defp decimals(0), do: gettext("A whole number, with no decimals.")
  defp decimals(_some), do: gettext("Fewer decimals, please.")

  defp within(kept, options) do
    cond do
      kept < (options[:min] || 0) ->
        {:error, gettext("{$least} or more.", least: shown(options[:min] || 0, options))}

      kept > (options[:max] || kept) ->
        {:error, gettext("{$most} or less.", most: shown(options[:max], options))}

      true ->
        {:ok, kept}
    end
  end

  defp shown(kept, options) do
    number = Float.round(kept / (options[:each] || 1), options[:decimals] || 0)
    whole = trunc(number)
    Localized.number(if(number == whole, do: whole, else: number))
  end
end
