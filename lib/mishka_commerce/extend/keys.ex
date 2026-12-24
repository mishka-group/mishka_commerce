# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Keys do
  @moduledoc """
  Which API key a caller holds, for whatever answers calls from outside (`MishkaCommerce.Extend.ApiKey`):

      with {:ok, key} <- Keys.open(token), true <- Keys.may?(key, "orders:read") do
        read_orders(tenant: key.site_id)
      end

  A key that is unknown, revoked, over or not written like one gives the same `:error`, and one that is not written like a key
  asks the database nothing.

  `rights` of the key `open/1` answers are the ones it has **now**: what it was given, less what the person who made it does not hold
  any more (ADR 0081). So open it for each call, and never keep one.
  """

  alias AshAuthentication.Base
  alias MishkaCommerce.Extend.ApiKey
  alias MishkaCommerce.Extend.Changes.MakeKey

  @system [authorize?: false]
  @minute 60
  @longest 120

  @doc "The live key `token` is, of whichever store it opens, with the rights it has now. It notes that the key was used."
  @spec open(term()) :: {:ok, ApiKey.t()} | :error
  def open(token) when is_binary(token) and byte_size(token) <= @longest do
    with {:ok, secret} <- secret(token),
         {:ok, %ApiKey{} = key} <-
           MishkaCommerce.api_key_by_hash(:crypto.hash(:sha256, secret), @system) do
      key = used(key)
      %{lost: lost} = Ash.load!(key, :lost, [tenant: key.site_id] ++ @system)
      {:ok, %{key | rights: key.rights -- lost}}
    else
      _no_key -> :error
    end
  end

  def open(_no_token), do: :error

  @doc "Whether the key `open/1` answered may do it (`MishkaCommerce.Extend.Rights`)."
  @spec may?(ApiKey.t(), String.t()) :: boolean()
  def may?(%ApiKey{rights: rights}, right), do: right in rights

  @doc "How a key is shown after the one time: its beginning and its last four letters."
  @spec mask(ApiKey.t() | %{last4: String.t()}) :: String.t()
  def mask(%{last4: last4}), do: "#{MakeKey.prefix()}_••••••••#{last4}"

  defp secret(token) do
    with [prefix, secret, crc] <- String.split(token, "_", parts: 3),
         true <- prefix == MakeKey.prefix(),
         {:ok, <<_random::binary-size(32), _id::binary-size(16)>> = secret} <-
           Base.bindecode62(secret),
         {:ok, crc} <- Base.decode62(crc),
         true <- crc == :erlang.crc32(secret) do
      {:ok, secret}
    else
      _not_a_key -> :error
    end
  end

  defp used(%ApiKey{last_used_at: at} = key) do
    if at == nil or DateTime.diff(DateTime.utc_now(), at) >= @minute,
      do: MishkaCommerce.note_api_key_used!(key, [tenant: key.site_id] ++ @system),
      else: key
  end
end
