# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Helpers do
  @moduledoc """
  What the buyers' resources share: the lock on a customer, what is left of their credit, the words of a tag, and what a broadcast of a
  buyer's row may carry.
  """

  require Ash.Query

  alias Ash.Notifier.Notification
  alias MishkaCmsCore.Accounts.Types.Email
  alias MishkaCmsCore.Runtime.Idna
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.{Customer, StoreCredit}

  @events [:mishka_cms, :commerce_buyers]
  @separators [",", ";"]

  @doc """
  The customers `ids` of the store as they are now, locked until the transaction ends, in the order of their
  ids, so two people who take the same two never wait on each other. One the store has not is left out.
  """
  @spec lock([String.t()], String.t()) :: [struct()]
  def lock(ids, site_id) do
    Customer
    |> Ash.Query.filter(id in ^ids)
    |> Ash.Query.sort(:id)
    |> Ash.Query.lock(:for_update)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  @doc """
  An email as it is kept and compared: no blanks around it, in small letters, and its domain as the mail goes by
  (`MishkaCmsCore.Accounts.Types.Email.normalize/1`), so the two spellings of one mailbox are one. One that cannot be written
  that way is kept as it is.

      email(" Ann@Bücher.example ")   #=> "ann@xn--bcher-kva.example"
  """
  @spec email(term()) :: String.t() | nil
  def email(text) when is_binary(text),
    do: text |> String.trim() |> Email.normalize() |> String.downcase()

  def email(%{} = email), do: email |> to_string() |> email()
  def email(_none), do: nil

  @doc "The email for a person to read, its domain in their letters where that is safe (`MishkaCmsCore.Runtime.Idna.display/1`)."
  @spec readable(term()) :: String.t() | nil
  def readable(nil), do: nil

  def readable(email) do
    case email |> to_string() |> String.split("@") do
      [name, domain] -> name <> "@" <> Idna.display(domain)
      other -> Enum.join(other, "@")
    end
  end

  @doc "What a person typed to find somebody by: a whole email as it is kept, any other text as it is."
  @spec sought(String.t()) :: String.t()
  def sought(text), do: if(String.contains?(text, "@"), do: email(text), else: text)

  @doc "The ways the email may have been kept before both spellings were one: as `email/1` gives it, and as a person reads it."
  @spec spellings(term()) :: [String.t()]
  def spellings(email) do
    kept = email(email)
    Enum.uniq([kept, readable(kept)])
  end

  @doc "A tag as it is kept: one blank between words, none around them."
  @spec tag(String.t()) :: String.t()
  def tag(text), do: text |> String.split() |> Enum.join(" ")

  @doc "Whether two tags are the same to a person."
  @spec same_tag?(String.t(), String.t()) :: boolean()
  def same_tag?(one, other), do: String.downcase(one) == String.downcase(other)

  @doc "Whether a tag holds what parts one tag from the next in a file or a typed list."
  @spec parted?(String.t()) :: boolean()
  def parted?(tag), do: String.contains?(tag, @separators)

  @doc """
  What a table is told of a changed row: its id and its store, and nothing a buyer typed. The table reads the
  row again as its own reader.
  """
  @spec only_ids(Notification.t()) :: Notification.t()
  def only_ids(%Notification{resource: resource, data: %{id: id, site_id: site_id}} = heard) do
    row = struct(resource, id: id, site_id: site_id)

    %Notification{
      resource: resource,
      domain: heard.domain,
      action: heard.action,
      data: row
    }
  end

  @doc "The same for a row of a customer's: the id is the customer's, whose page and line changed."
  @spec of_customer(Notification.t()) :: Notification.t()
  def of_customer(%Notification{data: %{customer_id: customer_id, site_id: site_id}} = heard) do
    row = struct(Customer, id: customer_id, site_id: site_id)
    %Notification{resource: Customer, domain: heard.domain, action: heard.action, data: row}
  end

  @doc "Counts one thing that happened, without a word of whose it was. The names are in `MishkaCommerce.Buyers`."
  @spec count(atom(), String.t(), map()) :: :ok
  def count(what, site_id, about \\ %{}),
    do: :telemetry.execute(@events ++ [what], %{count: 1}, Map.put(about, :site_id, site_id))

  @doc """
  The store credit left to a customer: the sum of the lines, in the ledger's currency while something is left in
  it, else in the store's (ADR 0023). Who is about to write a line locks the customer first.
  """
  @spec balance(String.t(), String.t()) :: Money.t()
  def balance(customer_id, site_id) do
    lines = Ash.Query.filter(StoreCredit, customer_id == ^customer_id)
    opts = [tenant: site_id, authorize?: false]

    nothing = Decimal.new(0)
    %{left: left} = Ash.aggregate!(lines, [{:left, :sum, field: :worth, default: nothing}], opts)

    if Decimal.eq?(left, 0),
      do: Amount.of(MishkaCommerce.public_store_profile!(opts).currency, 0),
      else: lines |> last_currency(opts) |> Amount.of(left)
  end

  defp last_currency(lines, opts) do
    lines
    |> Ash.Query.sort(inserted_at: :desc, id: :desc)
    |> Ash.Query.limit(1)
    |> Ash.read_one!(opts)
    |> then(& &1.amount.currency)
  end
end
