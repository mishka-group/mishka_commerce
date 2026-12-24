# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.Money do
  @moduledoc """
  An amount of money in a gervaz form: typed as people write it ("1,234.50", "1234,5", "$20"), kept as a
  `Money` (`MishkaCommerce.Amount`).

      field :price, MishkaCommerceWeb.FieldTypes.Money do
        required true
        options fn state -> MishkaCommerceWeb.FieldTypes.Money.options(state, min: 1) end

        ui do
          label fn -> dgettext("mishka_gervaz", "Price") end
        end
      end

  `options` is a keyword list:

    * `:currency` - the ISO 4217 code, needed. `options/2` finds the form's own
      (`MishkaCommerce.Helpers.FormStore.currency/1`): what the page handed, the record's, or its store's
    * `:min` and `:max` - the least and the most: a `Money`, or a number of the currency's whole units. `min: :above_zero`
      refuses nothing too. Nothing is below zero

  A field with `default 0` is one where nothing is an answer, such as a price that makes a delivery free. Its box is empty with a pale `0.00` in it while it is nothing, so what
  is typed stands alone, and an empty box is nothing again.

  A text that is no amount stays in the box as it was typed, with a sentence under it that says what to type
  instead. An empty box is no amount (`nil`).
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Helpers.{FormStore, TypedNumber}
  alias MishkaCommerceWeb.FieldTypes.Options

  @doc "The `options` of a money field of the form in `state`: its currency, and the bounds in `opts`."
  @spec options(map(), keyword()) :: keyword()
  def options(state, opts \\ []), do: Keyword.put_new(opts, :currency, FormStore.currency(state))

  @impl true
  def render(assigns, field) do
    options = Options.read(field, assigns.state)
    nothing = nothing(field, options[:currency])
    nothing? = nothing != nil and nothing?(assigns.value)

    assigns =
      assign(assigns,
        currency: options[:currency],
        text: if(nothing?, do: nil, else: text(assigns.value, options[:currency])),
        placeholder: if(nothing, do: Amount.typed(nothing), else: assigns.placeholder),
        required: Map.get(field, :required) == true
      )

    ~H"""
    <MishkaGervaz.Helpers.dynamic_component
      module={@module}
      function={:money_input}
      id={@id}
      name={@name}
      value={@text}
      currency={@currency}
      placeholder={@placeholder}
      disabled={@disabled}
      required={@required}
      phx_debounce={@phx_debounce}
    />
    """
  end

  defp nothing(%{default: 0}, "" <> currency), do: Amount.of(currency, 0)
  defp nothing(_field, _currency), do: nil

  defp nothing?(0), do: true
  defp nothing?(%Money{} = amount), do: Money.zero?(amount)
  defp nothing?(%{"amount" => _amount} = kept), do: kept |> Amount.held() |> nothing?()
  defp nothing?(_typed), do: false

  @impl true
  def parse_params(value, %{options: options} = field) do
    case read(value, options) do
      {:ok, nil} -> nothing(field, options[:currency])
      {:ok, amount} -> amount
      {:error, sentence} -> %{"typed" => TypedNumber.typed(value), "problem" => sentence}
    end
  end

  @impl true
  def validate(%{"problem" => sentence}, _config), do: {:error, sentence}
  def validate(value, _config), do: {:ok, value}

  @impl true
  def default_ui, do: %{type: :money}

  @doc "The amount in words, as the reader writes it: `$1,234.50`."
  @spec shown(term(), map(), map()) :: String.t() | nil
  def shown(%Money{} = amount, _field, _state), do: Amount.words(amount)
  def shown(_not_an_amount, _field, _state), do: nil

  @doc """
  The amount of `value`, typed or already read, held to the `:min` and `:max` of `options`, or the sentence that says what is
  wrong. `{:ok, nil}` for an empty one. A number is whole units of the currency, as the `default 0` of a field is.
  """
  @spec read(term(), keyword()) :: {:ok, Money.t() | nil} | {:error, String.t()}
  def read(nil, _options), do: {:ok, nil}
  def read(%{"typed" => typed}, options) when is_binary(typed), do: read(typed, options)
  def read(%Money{} = amount, options), do: within(amount, options)

  def read(units, options) when is_integer(units), do: units |> bound(options) |> within(options)

  def read(%{"amount" => _amount} = kept, options) do
    case Amount.held(kept) do
      nil -> {:error, sentence(:not_a_number, options[:currency] || "USD")}
      amount -> within(amount, options)
    end
  end

  def read(text, options) when is_binary(text) do
    case {String.trim(text), options[:currency]} do
      {"", _currency} ->
        {:ok, nil}

      {_text, nil} ->
        {:error, gettext("Pick the store first: the amount is in its currency.")}

      {text, currency} ->
        case Amount.read(text, currency) do
          {:ok, amount} -> within(amount, options)
          {:error, reason} -> {:error, sentence(reason, currency)}
        end
    end
  end

  def read(_hostile, options),
    do: {:error, sentence(:not_a_number, options[:currency] || "USD")}

  defp within(amount, options) do
    least = least(options[:min], options)
    most = bound(options[:max], options)

    cond do
      Money.negative?(amount) and not Money.positive?(least) ->
        {:error, sentence(:negative, options[:currency])}

      Amount.compare(amount, least) == :lt ->
        {:error, gettext("At least {$amount}.", amount: Amount.words(least))}

      most != nil and Amount.compare(amount, most) == :gt ->
        {:error, gettext("At most {$amount}.", amount: Amount.words(most))}

      true ->
        {:ok, amount}
    end
  end

  defp least(nil, options), do: Money.zero(options[:currency])
  defp least(:above_zero, options), do: Amount.least(options[:currency])
  defp least(bound, options), do: bound(bound, options)

  defp bound(nil, _options), do: nil
  defp bound(%Money{} = bound, _options), do: bound

  defp bound(bound, options), do: Amount.of(options[:currency], bound)

  defp sentence(:not_a_number, currency),
    do: gettext("Type an amount in digits, such as {$amount}.", amount: example(currency))

  defp sentence(:negative, _currency), do: gettext("An amount cannot be below zero.")
  defp sentence(:too_large, _currency), do: gettext("This amount is too large.")

  defp sentence(:too_many_decimals, currency) do
    case Amount.places(currency) do
      0 ->
        gettext("A whole amount: this money has no decimals.")

      count ->
        gettext(
          ".input {$count :number}\n.match $count\none {{One decimal at most.}}\n* {{At most {$count} decimals.}}",
          count: count
        )
    end
  end

  defp example(currency), do: currency |> Amount.of(12) |> Amount.typed()

  @doc "What stands in the box for `value`: the text that was typed, or the amount as a person types it."
  @spec text(term(), String.t() | nil) :: String.t() | nil
  def text(%{"typed" => typed}, _currency) when is_binary(typed), do: typed
  def text(%Money{} = amount, _currency), do: Amount.typed(amount)

  def text(%{"amount" => _amount} = kept, _currency),
    do: with(%Money{} = amount <- Amount.held(kept), do: Amount.typed(amount))

  def text(units, currency) when is_integer(units) and is_binary(currency),
    do: currency |> Amount.of(units) |> Amount.typed()

  def text(value, _currency) when is_binary(value), do: value
  def text(_none, _currency), do: nil
end
