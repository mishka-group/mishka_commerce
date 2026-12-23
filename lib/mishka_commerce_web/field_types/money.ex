# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.Money do
  @moduledoc """
  An amount of money in a gervaz form: typed as people write it ("1,234.50", "1234,5", "$20"), kept as a whole
  number of the currency's smallest unit (`price_minor`).

      field :price_minor, MishkaCommerceWeb.FieldTypes.Money do
        required true
        options fn state -> MishkaCommerceWeb.FieldTypes.Money.options(state, min: 100) end

        ui do
          label fn -> dgettext("mishka_gervaz", "Price") end
        end
      end

  `options` is a keyword list:

    * `:currency` - the ISO 4217 code, needed. `options/2` finds the form's own
      (`MishkaCommerce.Helpers.FormStore.currency/1`): what the page handed, the record's, or its store's
    * `:min` and `:max` - the least and the most. Nothing is below zero
    * `:kept` - `:amount` for a field that keeps a `Money` (`MishkaCommerce.Amount`)

  A text that is no amount stays in the box as it was typed, with a sentence under it that says what to type
  instead. An empty box is no amount (`nil`).
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Helpers.{FormStore, TypedNumber}
  alias MishkaCommerce.Money, as: Old
  alias MishkaCommerceWeb.FieldTypes.Options

  @doc "The `options` of a money field of the form in `state`: its currency, and the bounds in `opts`."
  @spec options(map(), keyword()) :: keyword()
  def options(state, opts \\ []), do: Keyword.put_new(opts, :currency, FormStore.currency(state))

  @impl true
  def render(assigns, field) do
    options = Options.read(field, assigns.state)

    assigns =
      assign(assigns,
        currency: options[:currency],
        text: text(assigns.value, options[:currency]),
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

  @impl true
  def parse_params(value, %{options: options}) do
    case read(value, options) do
      {:ok, minor} -> minor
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

  def shown(minor, field, state) when is_integer(minor) do
    with currency when is_binary(currency) <- Options.read(field, state)[:currency],
         do: minor |> old(currency: currency) |> Amount.words()
  end

  def shown(_not_an_amount, _field, _state), do: nil

  @doc """
  The amount of `value`, typed or already read, held to the `:min` and `:max` of `options`, or the sentence that says what is
  wrong. `{:ok, nil}` for an empty one.

  A bound is a `Money`, or a number of the currency's whole units; `min: :above_zero` refuses nothing too. While areas still
  keep whole numbers of the smallest unit, that is what is read and answered without `kept: :amount`.
  """
  @spec read(term(), keyword()) :: {:ok, Money.t() | integer() | nil} | {:error, String.t()}
  def read(value, options) do
    case {amount(value, options), options[:kept]} do
      {{:ok, %Money{} = amount}, :amount} -> {:ok, amount}
      {{:ok, %Money{} = amount}, _minor} -> {:ok, Old.from_pay(amount).minor}
      {nothing_or_wrong, _kept} -> nothing_or_wrong
    end
  end

  defp amount(nil, _options), do: {:ok, nil}
  defp amount(%{"typed" => typed}, options) when is_binary(typed), do: amount(typed, options)
  defp amount(%Money{} = amount, options), do: within(amount, options)
  defp amount(minor, options) when is_integer(minor), do: minor |> old(options) |> within(options)

  defp amount(%{"amount" => _amount} = kept, options) do
    case Amount.held(kept) do
      nil -> {:error, sentence(:not_a_number, options[:currency] || "USD")}
      amount -> within(amount, options)
    end
  end

  defp amount(text, options) when is_binary(text) do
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

  defp amount(_hostile, options),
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

  defp bound(bound, options) do
    if options[:kept] == :amount,
      do: Amount.of(options[:currency], bound),
      else: old(bound, options)
  end

  defp old(minor, options) do
    {:ok, old} = Old.new(minor, options[:currency])
    Old.now(old)
  end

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

  def text(minor, currency) when is_integer(minor) and is_binary(currency),
    do: minor |> old(currency: currency) |> Amount.typed()

  def text(value, _currency) when is_binary(value), do: value
  def text(_none, _currency), do: nil
end
