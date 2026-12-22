# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Tenant do
  @moduledoc """
  The name mishka_pay knows a store by (ADR 0005): `"commerce:<site_id>:<key_set>"`, one for the store's
  test keys and one for its live ones.

      Tenant.name(site_id, :live)
      #=> "commerce:0190a3...:live"
      Tenant.parse("commerce:0190A3...:live")
      #=> {:ok, %{site_id: "0190a3...", key_set: :live}}

  `parse/1` is strict: any other shape is `:error`, so another package's payments on the same node are never
  taken for ours. What it answers is the store's own id, however the asked name was spelled.

  A payment's row is kept by `site_id`, and mishka_pay runs its actions in the tenant it knows.
  `site_id/1` brings the two together, as the `parse_attribute` of those resources.

  Only the written form of an id is one: 16 raw bytes are a uuid to Ecto too.
  """

  @prefix "commerce:"
  @key_sets [:test, :live]

  @typedoc "Which of a store's two sets of keys."
  @type key_set :: :test | :live

  @doc "The two sets of keys."
  @spec key_sets() :: [key_set()]
  def key_sets, do: @key_sets

  @doc "The name of the store's `key_set` at mishka_pay."
  @spec name(String.t(), key_set()) :: String.t()
  def name(site_id, key_set) when is_binary(site_id) and key_set in @key_sets,
    do: "#{@prefix}#{site_id}:#{key_set}"

  @doc "The store and the set of keys a name stands for."
  @spec parse(term()) :: {:ok, %{site_id: String.t(), key_set: key_set()}} | :error
  def parse(@prefix <> rest) do
    with [id, set] <- String.split(rest, ":"),
         {:ok, key_set} <- key_set(set),
         {:ok, site_id} <- uuid(id) do
      {:ok, %{site_id: site_id, key_set: key_set}}
    else
      _another_shape -> :error
    end
  end

  def parse(_other), do: :error

  defp key_set("test"), do: {:ok, :test}
  defp key_set("live"), do: {:ok, :live}
  defp key_set(_other), do: :error

  defp uuid(id) when byte_size(id) == 36, do: Ecto.UUID.cast(id)
  defp uuid(_other), do: :error

  @doc "The store of an Ash tenant: a store's id as it is, or a name of ours. Nothing for another's name."
  @spec site_id(term()) :: String.t() | nil
  def site_id(tenant) when is_binary(tenant) do
    case {parse(tenant), uuid(tenant)} do
      {{:ok, %{site_id: site_id}}, _not_an_id} -> site_id
      {:error, {:ok, site_id}} -> site_id
      {:error, :error} -> nil
    end
  end

  def site_id(_other), do: nil

  @doc "The Ash tenant of a row a store's id is kept on, for a job that finds it: the id itself."
  @spec of_site(String.t()) :: String.t()
  def of_site(site_id), do: site_id
end
