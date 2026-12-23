# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.Rate do
  @moduledoc """
  What one unit of a currency is in another, in a gervaz form: typed as people write a number, kept as a
  `Decimal` with at most eight decimals, with a worked example under it that follows each key.

      field :rate, MishkaCommerceWeb.FieldTypes.Rate do
        options &MishkaCommerceWeb.FieldTypes.Rate.options/1
      end

  `options` is a keyword list, which `options/1` makes from the form: `:from`, the currency of the one unit (the
  page hands it as `base` in the form's `defaults`); `:to`, the record's or the one picked in the form's field `code`;
  and `:neat?`, whether the store rounds a shown price (`defaults`, `true` when not said).
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.TypedNumber
  alias MishkaCommerce.Money
  alias MishkaCommerce.Store.Helpers.Rates
  alias MishkaCommerceWeb.FieldTypes.Options

  @doc "The `options` of the rate of the form in `state`."
  @spec options(map()) :: keyword()
  def options(%{defaults: defaults} = state) do
    given = defaults || %{}
    [from: given[:base], to: to(state), neat?: Map.get(given, :neat?, true)]
  end

  defp to(%{form: %{data: %{code: code}}}) when is_binary(code), do: code
  defp to(%{field_values: %{code: code}}) when is_binary(code) and code != "", do: code

  defp to(%{form: %Phoenix.HTML.Form{} = form}) do
    case Phoenix.HTML.Form.input_value(form, :code) do
      code when is_binary(code) and code != "" -> code
      _none -> nil
    end
  end

  defp to(_state), do: nil

  @impl true
  def render(assigns, field) do
    options = Options.read(field, assigns.state)

    assigns =
      assign(assigns,
        from: options[:from],
        to: options[:to],
        text: assigns.value |> kept(field, assigns.state) |> text(),
        example: example(assigns.value, options),
        required: Map.get(field, :required) == true
      )

    ~H"""
    <div class="flex items-center gap-2.5">
      <span
        :if={@from}
        dir="ltr"
        class="flex-none text-[13px] font-bold whitespace-nowrap text-[#17161a]"
      >
        1 {@from} =
      </span>
      <MishkaGervaz.Helpers.dynamic_component
        module={@module}
        function={:money_input}
        id={@id}
        name={@name}
        value={@text}
        currency={@to}
        placeholder={@placeholder}
        disabled={@disabled}
        required={@required}
        phx_debounce={@phx_debounce}
        described_by={@id && @id <> "-example"}
        class="flex-auto"
      />
    </div>
    <p
      id={@id && @id <> "-example"}
      role="status"
      class="mt-2 mb-0 text-xs font-semibold text-[#3a382f]"
      data-testid="commerce-rate-example"
    >
      {@example}
    </p>
    """
  end

  @doc """
  The example under the box: a price of the store, and what a visitor reads, with what it comes to first when it is
  rounded for them. Nothing while either currency or the rate is unknown.
  """
  @spec example(term(), keyword()) :: String.t() | nil
  def example(value, options) do
    with %{from: from, to: to} when is_binary(from) and is_binary(to) and from != to <-
           Map.new(options),
         {:ok, %Decimal{} = rate} <- read(value),
         rates = %Rates{base: from, neat?: options[:neat?] != false, rates: %{to => rate}},
         {:ok, worked} <- Rates.worked(rates, to) do
      said(worked)
    else
      _not_yet -> nil
    end
  end

  defp said(%{price: price, comes_to: same, shown: same}) do
    gettext("A price of {$price} is shown as {$shown}.",
      price: Money.format(price),
      shown: Money.format(same)
    )
  end

  defp said(%{price: price} = worked) do
    gettext("A price of {$price} comes to {$exact}. {$rounded}",
      price: Money.format(price),
      exact: Money.format(worked.comes_to),
      rounded: rounded(worked)
    )
  end

  defp rounded(%{comes_to: %{minor: exact}, shown: %{minor: more} = shown}) when more > exact,
    do: gettext("Visitors see it rounded up to {$shown}.", shown: Money.format(shown))

  defp rounded(%{shown: shown}),
    do: gettext("Visitors see it rounded to {$shown}.", shown: Money.format(shown))

  @impl true
  def parse_params(value, _config) do
    case read(value) do
      {:ok, rate} -> rate
      {:error, sentence} -> %{"typed" => typed(value), "problem" => sentence}
    end
  end

  @impl true
  def validate(%{"problem" => sentence}, _config), do: {:error, sentence}
  def validate(value, _config), do: {:ok, value}

  @impl true
  def default_ui, do: %{type: :rate}

  @doc "The rate as the reader writes it."
  @spec shown(term(), map(), map()) :: String.t() | nil
  def shown(%Decimal{} = rate, _field, _state), do: written(rate)
  def shown(_not_a_rate, _field, _state), do: nil

  @doc "The rate in the reader's digits, every decimal of it."
  @spec written(Decimal.t()) :: String.t()
  def written(%Decimal{} = rate) do
    plain = Decimal.normalize(rate)
    Localized.number(plain, fractional_digits: plain |> Decimal.scale() |> max(0))
  end

  @doc "The rate `value` says, typed or already read. `{:ok, nil}` for an empty one."
  @spec read(term()) :: {:ok, Decimal.t() | nil} | {:error, String.t()}
  def read(nil), do: {:ok, nil}
  def read(%Decimal{} = rate), do: within(rate)
  def read(%{"typed" => typed}) when is_binary(typed), do: read(typed)

  def read(text) when is_binary(text) do
    case String.trim(text) do
      "" -> {:ok, nil}
      text -> text |> TypedNumber.read(decimals: Rates.decimals()) |> bounded()
    end
  end

  def read(_hostile), do: bounded({:error, :not_a_number})

  defp bounded({:ok, rate}), do: within(rate)

  defp bounded({:error, :too_many_decimals}),
    do:
      {:error,
       gettext(
         ".input {$count :number}\n.match $count\none {{At most {$count} decimal.}}\n* {{At most {$count} decimals.}}",
         count: Rates.decimals()
       )}

  defp bounded({:error, :not_a_number}),
    do:
      {:error,
       gettext("Type a number, such as {$number}.", number: Localized.number(Decimal.new("0.92")))}

  defp bounded({:error, _below_or_above}), do: out_of_bounds()

  defp within(rate), do: if(Rates.rate?(rate), do: {:ok, rate}, else: out_of_bounds())

  defp out_of_bounds, do: {:error, gettext("A rate is more than 0 and at most 1,000,000.")}

  # The form holds a kept rate in all the decimals of its column. What a person types is left as it is.
  defp kept(value, %{name: name}, %{form: %{data: %{} = record}}) when is_binary(value) do
    case record do
      %{^name => %Decimal{} = rate} -> if Decimal.to_string(rate) == value, do: rate, else: value
      _new -> value
    end
  end

  defp kept(value, _field, _state), do: value

  defp text(%{"typed" => typed}) when is_binary(typed), do: typed

  defp text(%Decimal{} = rate) do
    {decimal, _group} = TypedNumber.marks()
    rate |> Decimal.normalize() |> Decimal.to_string(:normal) |> String.replace(".", decimal)
  end

  defp text(value) when is_binary(value), do: value
  defp text(_none), do: nil

  defp typed(value) when is_binary(value), do: value
  defp typed(%{"typed" => typed}) when is_binary(typed), do: typed
  defp typed(_hostile), do: ""
end
