# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.Currencies do
  @moduledoc """
  The currencies as the choices of a field, in people's words: "Euro (EUR)" in the reader's language
  (Unicode CLDR, through `Localize`). They are the ones in use today that a shop can charge in; a row keeps the ISO 4217 code.

  A code that begins with X belongs to no country: gold, a test, a unit of account. Five of them are the money of several
  countries, and are here.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaPay.Money, as: PayMoney

  @shared ~w(XAF XCD XCG XOF XPF)

  @doc "Every currency in use, `{name, code}` by name. Made once for each language and kept."
  @spec options() :: [{String.t(), String.t()}]
  def options do
    key = {__MODULE__, to_string(Localize.get_locale())}

    case :persistent_term.get(key, nil) do
      nil -> tap(made(), &:persistent_term.put(key, &1))
      options -> options
    end
  end

  @doc "Whether `code` is one of them."
  @spec known?(term()) :: boolean()
  def known?(code), do: List.keymember?(options(), code, 1)

  @doc "The `validator:` of a field that holds one. An empty one is left to the attribute, which says it is required."
  @spec valid(atom(), String.t() | nil) ::
          {:ok, atom(), String.t() | nil} | {:error, atom(), String.t()}
  def valid(field, nil), do: {:ok, field, nil}

  def valid(field, code) do
    if known?(code),
      do: {:ok, field, code},
      else: {:error, field, dgettext_noop("errors", "This is no currency we know.")}
  end

  @doc "What people call `code` in the reader's language: \"US dollar\" for USD."
  @spec name(String.t()) :: String.t()
  def name(code) do
    case Localize.Currency.currency_for_code(code) do
      {:ok, %{count: %{one: name}}} -> name
      {:ok, %{name: name}} -> name
      {:error, _unknown} -> code
    end
  end

  @doc """
  Any ISO 4217 code as text in capitals, one that is out of use too, as an old order may have. `valid/2` takes only what is in
  use today. For the `validator:` of a guarded_struct.
  """
  @spec code(atom(), term()) :: {:ok, atom(), String.t()} | {:error, atom(), String.t()}
  def code(field, code) when is_binary(code) do
    with {:ok, ^field, known} <- PayMoney.currency_field(field, code),
         do: {:ok, field, to_string(known)}
  end

  def code(field, _not_text), do: PayMoney.currency_field(field, "")

  @doc "`options/0` without the codes in `taken`."
  @spec options([String.t()]) :: [{String.t(), String.t()}]
  def options(taken), do: Enum.reject(options(), fn {_name, code} -> code in taken end)

  defp made do
    {:ok, known} = Localize.Currency.currencies_for_locale(:en)

    known
    |> Enum.filter(fn {_code, currency} ->
      Localize.Currency.current?(currency) and Localize.Currency.tender?(currency) and
        Localize.Currency.unannotated?(currency)
    end)
    |> Enum.map(fn {code, _currency} -> to_string(code) end)
    |> Enum.filter(&(money?(&1) and match?({:ok, _field, _code}, code(:currency, &1))))
    |> Enum.map(&{"#{name(&1)} (#{&1})", &1})
    |> Localized.sort_by(&elem(&1, 0))
  end

  defp money?("X" <> _rest = code), do: code in @shared
  defp money?(_code), do: true
end
