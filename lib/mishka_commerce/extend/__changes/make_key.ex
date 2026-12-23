# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Changes.MakeKey do
  @moduledoc """
  Makes the key of a `MishkaCommerce.Extend.ApiKey`, in the shape of ash_authentication's `api_key` strategy, so the host's API
  can take it: `mcom_<base62 of 32 random bytes and the row's id>_<base62 of their CRC32>`.

  The row gets the SHA-256 of those 48 bytes and the last four letters. The key is put in the metadata of the answer after the
  row is written, where no log and no other reader has it.

  Base 62 reads a number, which has no zeros in front, so a short one is filled up.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias AshAuthentication.Base

  @prefix "mcom"
  @day 86_400

  @doc "What every key of a store starts with."
  @spec prefix() :: String.t()
  def prefix, do: @prefix

  @impl true
  def change(changeset, _opts, %{actor: actor}) do
    id = Ecto.UUID.bingenerate()
    secret = random() <> id
    key = "#{@prefix}_#{Base.encode62(secret)}_#{Base.encode62(:erlang.crc32(secret))}"

    changeset
    |> Changeset.force_change_attributes(%{
      id: Ecto.UUID.load!(id),
      key_hash: :crypto.hash(:sha256, secret),
      last4: String.slice(key, -4, 4),
      made_by_id: actor && Map.get(actor, :id),
      ends_at: ends(Changeset.get_argument(changeset, :days))
    })
    |> Changeset.after_action(fn _changeset, made ->
      {:ok, Ash.Resource.put_metadata(made, :plaintext_api_key, key)}
    end)
  end

  defp ends(nil), do: nil
  defp ends(days), do: DateTime.add(DateTime.utc_now(), days * @day, :second)

  defp random do
    case :crypto.strong_rand_bytes(32) do
      <<0, _rest::binary>> -> random()
      bytes -> bytes
    end
  end
end
