# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Changes.Posted do
  @moduledoc """
  Writes one line of the store credit ledger (`MishkaCommerce.Buyers.StoreCredit`): the argument `amount`
  added, or taken when the way is `:take`, off what the customer has now.

  The customer is locked first, so the sum it is counted against is the last one, and a second line waits for
  this one. What would leave less than nothing is refused with what is left. `merging: true` is for the lines
  of a merge, whose first customer has already given way.

  A ledger has one currency, its store's. After a store changed its currency a line is refused while something
  is left in the old one: that is taken away or spent first.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias Ash.Error.Changes.{InvalidAttribute, InvalidChanges}
  alias MishkaCommerce.Buyers.Changes.{Happened, StillHere}
  alias MishkaCommerce.Buyers.{Helpers, StoreCredit}
  alias MishkaCommerce.Money

  @missing dgettext_noop("errors", "This customer is not one of the store.")
  @old_currency dgettext_noop(
                  "errors",
                  "There is credit left in the currency the store had before. Take it away first."
                )

  @impl true
  def change(changeset, opts, context) do
    changeset
    |> Changeset.before_action(&posted(&1, opts))
    |> Changeset.after_action(fn changeset, line ->
      with {:ok, _written} <- written(changeset, line, context) do
        Helpers.count(:credit, line.site_id, %{kind: line.kind})
        {:ok, line}
      end
    end)
  end

  defp posted(%{valid?: false} = changeset, _opts), do: changeset

  defp posted(%{tenant: site_id} = changeset, opts) do
    customer_id = Changeset.get_attribute(changeset, :customer_id)

    with [customer] <- Helpers.lock([customer_id], site_id),
         nil <- if(!opts[:merging], do: StillHere.why_not(customer)),
         {left, currency} <- left(customer_id, site_id),
         :ok <- same_currency(left, currency, way(changeset, opts), site_id) do
      put(changeset, left, currency, signed(changeset, opts))
    else
      [] -> refused(changeset, @missing)
      sentence when is_binary(sentence) -> refused(changeset, sentence)
    end
  end

  defp refused(changeset, sentence),
    do: Changeset.add_error(changeset, InvalidChanges.exception(fields: [:id], message: sentence))

  defp signed(changeset, opts) do
    amount = Changeset.get_argument(changeset, :amount)
    if way(changeset, opts) == :take, do: -amount, else: amount
  end

  defp way(changeset, opts), do: opts[:way] || Changeset.get_argument(changeset, :way) || :add

  # What is left, and in which currency: the ledger's while something is left in it, else the store's.
  defp left(customer_id, site_id) do
    lines = Ash.Query.filter(StoreCredit, customer_id == ^customer_id)
    opts = [tenant: site_id, authorize?: false]

    case Ash.sum!(lines, :amount_minor, opts) || 0 do
      0 -> {0, MishkaCommerce.public_store_profile!(opts).currency}
      left -> {left, lines |> Ash.first!(:currency, opts)}
    end
  end

  # A line that takes is in the ledger's own currency, whatever the store counts in now.
  defp same_currency(0, _currency, _way, _site_id), do: :ok
  defp same_currency(_left, _currency, :take, _site_id), do: :ok

  defp same_currency(_left, currency, _add, site_id) do
    case MishkaCommerce.public_store_profile!(tenant: site_id, authorize?: false) do
      %{currency: ^currency} -> :ok
      _changed -> @old_currency
    end
  end

  defp put(changeset, left, currency, amount) when left + amount < 0 do
    Changeset.add_error(changeset, short(left, currency))
  end

  defp put(changeset, left, currency, amount) do
    changeset
    |> Changeset.force_change_attribute(:amount_minor, amount)
    |> Changeset.force_change_attribute(:currency, currency)
    |> Changeset.force_change_attribute(:balance_after_minor, left + amount)
  end

  defp short(0, _currency),
    do: [field: :amount, message: dgettext_noop("errors", "has no balance to be taken from")]

  defp short(left, currency) do
    {:ok, money} = Money.new(left, currency)

    InvalidAttribute.exception(
      field: :amount,
      message: dgettext_noop("errors", "is more than the balance, which is %{left}"),
      vars: [left: Money.format(money)]
    )
  end

  # A merge writes one line of its own in the history, not one for the credit too.
  defp written(_changeset, %{kind: :moved}, _context), do: {:ok, nil}

  defp written(changeset, line, context) do
    facts = %{"amount_minor" => abs(line.amount_minor), "currency" => line.currency}
    Happened.write(line, kind(line), facts, Happened.staff(changeset, context))
  end

  defp kind(%{kind: :by_hand, amount_minor: amount}) when amount > 0, do: :credit_given
  defp kind(%{kind: :by_hand}), do: :credit_taken
  defp kind(%{kind: :refund}), do: :credit_refund
  defp kind(%{kind: :spent}), do: :credit_spent
  defp kind(%{kind: :expired}), do: :credit_expired
end
