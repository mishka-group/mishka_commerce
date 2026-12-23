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

  A line that takes is in the ledger's own currency, whatever the store counts in now, and an amount in another one is
  refused. A merge writes one line of its
  own in the history, and none for the credit it moves.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias Ash.Error.Changes.{InvalidAttribute, InvalidChanges}
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.Changes.{Happened, StillHere}
  alias MishkaCommerce.Buyers.Helpers

  @missing dgettext_noop("errors", "This customer is not one of the store.")
  @old_currency dgettext_noop(
                  "errors",
                  "There is credit left in the currency the store had before. Take it away first."
                )
  @another dgettext_noop("errors", "is in another currency than the balance")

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
         left = Helpers.balance(customer_id, site_id),
         way = way(changeset, opts),
         :ok <- same_currency(left, way, site_id) do
      put(changeset, left, signed(Changeset.get_argument(changeset, :amount), way))
    else
      [] -> refused(changeset, @missing)
      sentence when is_binary(sentence) -> refused(changeset, sentence)
    end
  end

  defp refused(changeset, sentence),
    do: Changeset.add_error(changeset, InvalidChanges.exception(fields: [:id], message: sentence))

  defp signed(amount, :take), do: Money.negate!(amount)
  defp signed(amount, :add), do: amount

  defp way(changeset, opts), do: opts[:way] || Changeset.get_argument(changeset, :way) || :add

  defp same_currency(_left, :take, _site_id), do: :ok

  defp same_currency(%Money{currency: currency} = left, :add, site_id) do
    if Money.zero?(left) or to_string(currency) == charged_in(site_id),
      do: :ok,
      else: @old_currency
  end

  defp charged_in(site_id),
    do: MishkaCommerce.public_store_profile!(tenant: site_id, authorize?: false).currency

  defp put(changeset, %Money{currency: currency} = left, %Money{currency: currency} = amount) do
    after_it = Money.add!(left, amount)

    if Money.negative?(after_it) do
      Changeset.add_error(changeset, short(left))
    else
      changeset
      |> Changeset.force_change_attribute(:amount, amount)
      |> Changeset.force_change_attribute(:balance_after, after_it)
    end
  end

  defp put(changeset, _left, _in_another_currency),
    do: Changeset.add_error(changeset, field: :amount, message: @another)

  defp short(left) do
    if Money.zero?(left),
      do: [field: :amount, message: dgettext_noop("errors", "has no balance to be taken from")],
      else:
        InvalidAttribute.exception(
          field: :amount,
          message: dgettext_noop("errors", "is more than the balance, which is %{left}"),
          vars: [left: Amount.words(left)]
        )
  end

  defp written(_changeset, %{kind: :moved}, _context), do: {:ok, nil}

  defp written(changeset, line, context) do
    facts = %{
      "amount" => line.amount |> Money.abs() |> Amount.kept(),
      "source" => line.source && to_string(line.source)
    }

    Happened.write(line, kind(line), facts, Happened.staff(changeset, context))
  end

  defp kind(%{kind: :by_hand, amount: amount}),
    do: if(Money.positive?(amount), do: :credit_given, else: :credit_taken)

  defp kind(%{kind: :refund}), do: :credit_refund
  defp kind(%{kind: :spent}), do: :credit_spent
  defp kind(%{kind: :expired}), do: :credit_expired
end
