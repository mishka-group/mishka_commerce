# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Mailboxes do
  @moduledoc """
  Whether a store may write to an address, in one place for everything that writes: the back in stock emails, the
  newsletter, the reminders of a cart. What a buyer must be told of their own order (a receipt, a parcel) does
  not ask here.

  Whoever sends asks `quiet?/2` as the email leaves, whatever was decided before:

      case Mailboxes.quiet?(email, site_id) do
        true -> :ok
        false -> deliver(email, stop_key: Mailboxes.key(email, site_id))
      end

  Whoever decides whether to write opens the address first (`open/2`), in a transaction with what it writes. A
  yes of a customer (their consent) is another matter: an email needs the yes and an address that is not quiet.

  An address is its hash, made of the one spelling of `MishkaCommerce.Buyers.Helpers.email/1`. A row from before both spellings
  were one is found by the other hash: `quiet?/2` asks for both, and `open/2` makes it the row of the address, or, where that has
  one already, hands its stop on.
  """

  require Ash.Query

  alias MishkaCommerce.Buyers.Helpers
  alias MishkaCommerce.Store.Mailbox

  @emails_a_day 3

  @doc "The row of the address, made when there is none, and locked. Call it in a transaction."
  @spec open(String.Chars.t(), String.t()) :: Mailbox.t()
  def open(email, site_id) do
    [kept | before] = hashes(email)
    Enum.each(before, &move(&1, kept, site_id))

    Mailbox
    |> Ash.Changeset.for_create(:system_open, %{address_hash: kept}, as_system(site_id))
    |> Ash.create!()
  end

  defp move(before, kept, site_id) do
    case {locked(before, site_id), locked(kept, site_id)} do
      {nil, _kept} -> :ok
      {old, nil} -> set(old, %{address_hash: kept})
      {%{stopped_at: nil}, _kept} -> :ok
      {old, box} -> stop_for(old, box)
    end
  end

  defp stop_for(old, box) do
    set(box, %{stopped_at: box.stopped_at || old.stopped_at})
    Ash.destroy!(old, as_system(old.site_id))
  end

  defp locked(hash, site_id) do
    Mailbox
    |> Ash.Query.filter(address_hash == ^hash)
    |> Ash.Query.lock(:for_update)
    |> Ash.read_one!(as_system(site_id))
  end

  @doc "The row with this id as it is now, locked. Call it in a transaction."
  @spec lock(String.t(), String.t()) :: Mailbox.t()
  def lock(id, site_id) do
    Mailbox
    |> Ash.Query.filter(id == ^id)
    |> Ash.Query.lock(:for_update)
    |> Ash.read_one!(as_system(site_id))
  end

  @doc "Whether the owner of the address stopped the store's emails."
  @spec quiet?(String.Chars.t(), String.t()) :: boolean()
  def quiet?(email, site_id) do
    Mailbox
    |> Ash.Query.filter(address_hash in ^hashes(email) and not is_nil(stopped_at))
    |> Ash.exists?(as_system(site_id))
  end

  @doc "The key for the stop link of an email to the address."
  @spec key(String.Chars.t(), String.t()) :: String.t()
  def key(email, site_id), do: open(email, site_id).key

  @doc """
  Counts one email a stranger causes to the opened address, or answers `:full` when it got #{@emails_a_day} in a
  day already.
  """
  @spec count(Mailbox.t()) :: :ok | :full
  def count(%Mailbox{} = box) do
    now = DateTime.utc_now()

    case {fresh?(box.asks_since, now), box.asks} do
      {true, asks} when asks >= @emails_a_day -> :full
      {true, asks} -> set(box, %{asks: asks + 1})
      {false, _older} -> set(box, %{asks: 1, asks_since: now})
    end
  end

  defp fresh?(nil, _now), do: false
  defp fresh?(since, now), do: DateTime.diff(now, since, :hour) < 24

  @doc "Stops the emails to the address of the key. A key nobody has answers the same."
  @spec stop(String.t(), String.t()) :: :ok
  def stop(key, site_id), do: by_key(key, %{stopped_at: DateTime.utc_now()}, site_id)

  @doc "Lets the store write to the address of the key again. A key nobody has answers the same."
  @spec allow(String.t(), String.t()) :: :ok
  def allow(key, site_id), do: by_key(key, %{stopped_at: nil}, site_id)

  defp by_key(key, change, site_id) do
    Mailbox
    |> Ash.Query.filter(key == ^key)
    |> Ash.bulk_update!(:system_set, change, [strategy: :atomic] ++ as_system(site_id))

    :ok
  end

  @doc "The owner, who proved to be, wants the emails after all."
  @spec allow(Mailbox.t()) :: :ok
  def allow(%Mailbox{stopped_at: nil}), do: :ok
  def allow(%Mailbox{} = box), do: set(box, %{stopped_at: nil})

  @doc "Forgets the opened address. One that was stopped is kept, as its hash, so it stays stopped."
  @spec forget(Mailbox.t()) :: :ok
  def forget(%Mailbox{stopped_at: nil} = box), do: Ash.destroy!(box, as_system(box.site_id))
  def forget(%Mailbox{}), do: :ok

  defp set(box, change) do
    box |> Ash.Changeset.for_update(:system_set, change, as_system(box.site_id)) |> Ash.update!()
    :ok
  end

  defp hashes(email),
    do: email |> Helpers.spellings() |> Enum.map(&:crypto.hash(:sha256, &1))

  defp as_system(site_id), do: [tenant: site_id, authorize?: false]
end
