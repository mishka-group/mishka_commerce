# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Merge do
  @moduledoc """
  Makes one customer of two of the same store (`MishkaCommerce.merge_customer/3`). It is final.

  ## What moves

  Everything, in one transaction: the addresses, the notes, the tags, the store credit, the answers about
  news, the history, and what other parts of Commerce keep of a customer, each of which listens to
  `MishkaCommerce.Buyers.Signals`. When one of them fails, nothing has moved. `moves/2` says beforehand how much
  of each there is; a lane that adds a listener adds its line there.

  The one who stays:

    * keeps their email and their name, or takes the other's (`email_of`, `name_of`), and the other row then
      keeps theirs, so neither is lost;
    * keeps their account, or gets the other's when they have none. The other of two accounts has no
      customer in the store any more;
    * gets the phone, the local name, the language and the tax number they lack;
    * is blocked when either was, so a merge never lifts a block. No tax stays as it was set on them;
    * hears news only when the newest answer of the two was a yes.

  Who merges two buyers may not see discounts, and is told how many uses move all the same. The other gives way
  first, so that its email and its account are free for the one who stays.

  ## Who is asked

  Two customers of different stores, an erased one, one merged already and a customer with themself are refused
  first. Then the plugins are asked (`commerce:customer:before_merge`, with `%{customer: _, other: _}`), before
  the transaction opens; a refusal and a plugin that fails stop it. Then both are locked, and judged again as
  they are by then.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCommerce.Buyers.{Address, Customer, CustomerNote, Helpers, Signals}
  alias MishkaCommerce.Buyers.Changes.StillHere
  alias MishkaCommerce.Money
  alias MishkaCommerce.Offers.DiscountUse
  alias MishkaCommerce.Orders.Order

  @most_tags 20
  @itself dgettext_noop("errors", "A customer cannot be merged with themself.")
  @missing dgettext_noop("errors", "These two are not customers of one store, so they stay two.")
  @erased dgettext_noop(
            "errors",
            "An erased person cannot be merged: there is no name or email left to keep."
          )

  @typedoc "One line of what a merge moves: `count` for things, `amount` for money."
  @type move :: %{key: atom(), count: non_neg_integer(), amount: Money.t() | nil}

  @doc """
  What a merge moves away from `other`, a line for each part of Commerce that keeps something of a customer:

      Merge.moves(other, actor: admin)
      #=> [%{key: :addresses, count: 2, amount: nil}, ..., %{key: :credit, count: 3, amount: ~M[1800]}]
  """
  @spec moves(struct(), keyword()) :: [move()]
  def moves(%Customer{id: id, site_id: site_id, tags: tags}, opts) do
    opts = Keyword.put(opts, :tenant, site_id)

    [
      %{key: :addresses, count: count(Address, id, opts), amount: nil},
      %{key: :notes, count: count(CustomerNote, id, opts), amount: nil},
      %{key: :tags, count: length(tags), amount: nil},
      credit(id, opts),
      %{key: :discounts, count: used(id, site_id), amount: nil},
      %{key: :orders, count: ordered(id, site_id), amount: nil}
    ]
  end

  defp count(resource, id, opts),
    do: resource |> Ash.Query.filter(customer_id == ^id) |> Ash.count!(opts)

  defp used(id, site_id) do
    DiscountUse
    |> Ash.Query.filter(customer_id == ^id and is_nil(returned_at))
    |> Ash.count!(tenant: site_id, authorize?: false)
  end

  defp ordered(id, site_id) do
    Order
    |> Ash.Query.for_read(:of_customer, %{customer_id: id}, tenant: site_id, authorize?: false)
    |> Ash.count!()
  end

  defp credit(id, opts) do
    case Helpers.balance(id, opts[:tenant]) do
      %{minor: 0} -> %{key: :credit, count: 0, amount: nil}
      money -> %{key: :credit, count: 1, amount: money}
    end
  end

  @doc "Why `one` and `other` cannot become one customer, or nil when they can."
  @spec why_not(struct(), struct()) :: String.t() | nil
  def why_not(%{id: id}, %{id: id}), do: @itself
  def why_not(%{site_id: site_id}, %{site_id: another}) when site_id != another, do: @missing
  def why_not(%{erased_at: %DateTime{}}, _other), do: @erased
  def why_not(_one, %{erased_at: %DateTime{}}), do: @erased
  def why_not(one, other), do: StillHere.why_not(one) || StillHere.why_not(other)

  @impl true
  def change(changeset, _opts, _context) do
    changeset
    |> Changeset.before_action(&joined/1)
    |> Changeset.after_action(&moved/2)
  end

  @doc """
  The two customers the plugins are asked about before a merge (`MishkaCommerce.Resources.Changes.Ask`). Two who cannot
  become one are refused, and nobody is asked.
  """
  @spec asked(Changeset.t(), struct() | nil) ::
          {:ok, %{customer: struct(), other: struct()}} | {:error, Exception.t()}
  def asked(%{data: kept} = changeset, _actor) do
    with {:ok, %Customer{} = other} <- other(changeset),
         nil <- why_not(kept, other) do
      {:ok, %{customer: kept, other: other}}
    else
      sentence when is_binary(sentence) -> {:error, refusal(sentence)}
      _not_of_this_store -> {:error, refusal(@missing)}
    end
  end

  defp other(changeset) do
    Ash.get(Customer, Changeset.get_argument(changeset, :other_id),
      tenant: changeset.tenant,
      authorize?: false,
      not_found_error?: false
    )
  end

  defp refused(changeset, sentence),
    do: Changeset.add_error(changeset, refusal(sentence))

  defp refusal(sentence), do: InvalidChanges.exception(fields: [:id], message: sentence)

  defp joined(%{valid?: false} = changeset), do: changeset

  defp joined(%{data: %{id: id}, tenant: site_id} = changeset) do
    other_id = Changeset.get_argument(changeset, :other_id)

    with [_one, _two] = both <- Helpers.lock([id, other_id], site_id),
         {[kept], [other]} = Enum.split_with(both, &(&1.id == id)),
         nil <- why_not(kept, other) do
      facts = facts(kept, other, changeset)
      gave_way!(other, kept, changeset)

      changeset
      |> Changeset.set_context(%{gave_way: other})
      |> Changeset.force_change_attributes(facts)
    else
      sentence when is_binary(sentence) -> refused(changeset, sentence)
      _one_is_gone -> refused(changeset, @missing)
    end
  end

  defp facts(kept, other, changeset) do
    %{
      email: chosen(changeset, :email_of, kept, other).email,
      name: chosen(changeset, :name_of, kept, other).name,
      user_id: kept.user_id || other.user_id,
      local_name: kept.local_name || other.local_name,
      phone: kept.phone || other.phone,
      language: kept.language || other.language,
      tax_number: kept.tax_number || other.tax_number,
      blocked: kept.blocked or other.blocked,
      block_reason: kept.block_reason || other.block_reason,
      custom: Map.merge(other.custom, kept.custom),
      tags: tags(kept.tags, other.tags)
    }
  end

  defp chosen(changeset, choice, kept, other) do
    case Changeset.get_argument(changeset, choice) do
      :other -> other
      _kept -> kept
    end
  end

  defp not_chosen(changeset, choice, kept, other) do
    case Changeset.get_argument(changeset, choice) do
      :other -> kept
      _kept -> other
    end
  end

  defp tags(kept, other) do
    new = Enum.reject(other, fn tag -> Enum.any?(kept, &Helpers.same_tag?(&1, tag)) end)
    Enum.take(kept ++ new, @most_tags)
  end

  defp gave_way!(other, kept, %{tenant: site_id} = changeset) do
    opts = [tenant: site_id, authorize?: false]

    facts = %{
      merged_into_id: kept.id,
      email: not_chosen(changeset, :email_of, kept, other).email,
      name: not_chosen(changeset, :name_of, kept, other).name
    }

    other |> Changeset.for_update(:system_give_way, facts, opts) |> Ash.update!()

    Customer
    |> Ash.Query.for_read(:merged_with, %{id: other.id}, opts)
    |> Ash.read!()
    |> Enum.each(fn earlier ->
      earlier
      |> Changeset.for_update(:system_follow, %{merged_into_id: kept.id}, opts)
      |> Ash.update!()
    end)
  end

  defp moved(%{context: %{gave_way: %{id: from_id}}} = changeset, %{id: to_id} = kept) do
    signal = %{from_id: from_id, to_id: to_id}

    with :ok <-
           Ash.Signals.emit(changeset, Signals, :customer_merged, signal, authorize?: false) do
      Helpers.count(:merged, kept.site_id)
      {:ok, kept}
    end
  end
end
