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

  ## Sealed for its place

  A secret is sealed for one place: the store, the resource and the field (`place/3`). What was sealed for another is as unreadable
  as one of another server, so a sealed text that was copied into another row, by whatever way, opens nothing there (ADR 0083).

      at = Secret.place(webhook, :secret)
      sealed = Secret.seal("whsec_…", at)
      Secret.open(sealed, at)  #=> {:ok, "whsec_…"}

  One that was sealed before places were named is still read, and is sealed for its place the next time its row is saved.
  """

  alias Ash.Resource.Info
  alias MishkaCmsCore.Settings
  alias MishkaGervaz.Helpers

  @purpose "mishka_commerce secret"
  @sounds ~r/(\A|_)(api_?keys?|keys?|secrets?|tokens?|passwords?|passwd|passphrase|passcode|credentials?|pem)(_|\z)/

  @derive {Inspect, only: []}
  @enforce_keys [:text]
  defstruct [:text]

  @type t :: %__MODULE__{text: String.t()}

  @typedoc "Where a secret is kept (`place/3`)."
  @type place :: String.t()

  @doc "`text` wrapped."
  @spec new(String.t()) :: t()
  def new(text) when is_binary(text), do: %__MODULE__{text: text}

  @doc "The text of a wrapped secret, for the one who seals or checks it."
  @spec reveal(t()) :: String.t()
  def reveal(%__MODULE__{text: text}), do: text

  @doc """
  Where a secret is kept: the `attribute` of `row`, and its `name` in that when the attribute is a map. The row is a record, or
  `{resource, site_id}` while there is none yet.
  """
  @spec place(struct() | {module(), String.t() | nil}, atom(), String.t() | nil) :: place()
  def place(row, attribute, name \\ nil)

  def place({resource, site_id}, attribute, name) do
    where = Enum.join([Info.short_name(resource), attribute | List.wrap(name)], ".")
    "#{@purpose} #{site_id} #{where}"
  end

  def place(%resource{} = record, attribute, name),
    do: place({resource, Map.get(record, :site_id)}, attribute, name)

  @doc "What the row holds of `text`: it is read back with `open/2` at the same place and nowhere else."
  @spec seal(String.t(), place()) :: String.t()
  def seal(text, place) when is_binary(text) and text != "", do: Settings.seal(text, place)

  @doc """
  What `seal/2` made for this place, opened. `:unreadable` when it was made for another, or the key of the server
  (`secret_key_base`) changed since, so the secret must be typed again; `:none` when there is none.
  """
  @spec open(term(), place()) :: {:ok, String.t()} | :unreadable | :none
  def open(blank, _place) when blank in [nil, ""], do: :none

  def open(sealed, place) do
    case Settings.open(sealed, place) || Settings.open(sealed, @purpose) do
      nil -> :unreadable
      text -> {:ok, text}
    end
  end

  @doc "The sealed text of the row, sealed for its place when it still is from before places were named."
  @spec renewed(String.t(), place()) :: String.t()
  def renewed(sealed, place) do
    case Settings.open(sealed, @purpose) do
      nil -> sealed
      text -> seal(text, place)
    end
  end

  @doc "What a form may say of the secret a record holds: whether there is one, and whether it can be read."
  @spec kept(term(), place()) :: boolean() | :unreadable
  def kept(sealed, place) do
    case open(sealed, place) do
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
    if Helpers.exports?(struct, function, 0),
      do: struct |> apply(function, []) |> Enum.map(&to_string/1),
      else: []
  end

  @doc "Whether the name of a field sounds like one of a secret."
  @spec sounds?(String.t() | atom()) :: boolean()
  def sounds?(name), do: to_string(name) =~ @sounds
end
