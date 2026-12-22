# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.Secret do
  @moduledoc """
  A secret of a store: a provider's key, a webhook's password. Which fields of a settings struct are one, how
  it is wrapped on its way from the form to the row, and how it is sealed there.

  ## Which fields are secret

  The settings struct alone says it, and both the form (`MishkaCommerceWeb.FieldTypes.StructFields`) and the
  save (`MishkaCommerce.Resources.Changes.SealSecrets`) ask `names/1`. A text whose name has the word `key`,
  `secret`, `token`, `password`, `passphrase`, `credential` or `pem` in it is one by itself. The struct may
  name more, and what only sounds like one:

      def secrets, do: [:merchant_code]
      def not_secret, do: [:publishable_key]

  ## Wrapped

  In a log, a crash report or an error a wrapped secret reads `#MishkaCommerce.Helpers.Secret<...>`, and
  putting it in a text or in JSON raises, so one that was never sealed cannot reach the database.
  """

  alias MishkaCmsCore.Settings
  alias MishkaGervaz.Helpers

  @purpose "mishka_commerce secret"
  @sounds ~r/(\A|_)(api_?keys?|keys?|secrets?|tokens?|passwords?|passwd|passphrase|passcode|credentials?|pem)(_|\z)/

  @derive {Inspect, only: []}
  @enforce_keys [:text]
  defstruct [:text]

  @type t :: %__MODULE__{text: String.t()}

  @doc "`text` wrapped."
  @spec new(String.t()) :: t()
  def new(text) when is_binary(text), do: %__MODULE__{text: text}

  @doc "The text of a wrapped secret, for the one who seals or checks it."
  @spec reveal(t()) :: String.t()
  def reveal(%__MODULE__{text: text}), do: text

  @doc "What the row holds of `text`: it is read back with `open/1` and nothing else."
  @spec seal(String.t()) :: String.t()
  def seal(text) when is_binary(text) and text != "", do: Settings.seal(text, @purpose)

  @doc """
  What `seal/1` made, opened. `:unreadable` when the key of the server (`secret_key_base`) changed since, so
  the secret must be typed again; `:none` when there is none.
  """
  @spec open(term()) :: {:ok, String.t()} | :unreadable | :none
  def open(blank) when blank in [nil, ""], do: :none

  def open(sealed) do
    case Settings.open(sealed, @purpose) do
      nil -> :unreadable
      text -> {:ok, text}
    end
  end

  @doc "What a form may say of the secret a record holds: whether there is one, and whether it can be read."
  @spec kept(term()) :: boolean() | :unreadable
  def kept(sealed) do
    case open(sealed) do
      {:ok, _text} -> true
      :unreadable -> :unreadable
      :none -> false
    end
  end

  @doc "The names of the secret fields of a settings struct."
  @spec names(module()) :: [String.t()]
  def names(struct) do
    declared = said(struct, :secrets)
    open = said(struct, :not_secret)

    for %{kind: :field, name: name, type: type} <- struct.__fields__(),
        text = to_string(name),
        text in declared or (type =~ "String" and sounds?(text) and text not in open),
        do: text
  end

  defp said(struct, function) do
    case Helpers.exports?(struct, function, 0) do
      true -> struct |> apply(function, []) |> Enum.map(&to_string/1)
      false -> []
    end
  end

  @doc "Whether the name of a field sounds like one of a secret."
  @spec sounds?(String.t() | atom()) :: boolean()
  def sounds?(name), do: to_string(name) =~ @sounds
end
