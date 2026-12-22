# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.Currencies do
  @moduledoc """
  The currencies as the choices of a field, in people's words: "Euro (EUR)" in the reader's language
  (Unicode CLDR, through `Localize`). They are the ones in use today; a row keeps the ISO 4217 code.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Money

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
    |> Enum.filter(&match?({:ok, _money}, Money.zero(&1)))
    |> Enum.map(&{"#{Money.currency_name(&1)} (#{&1})", &1})
    |> Enum.sort_by(&elem(&1, 0))
  end
end
