# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Changes.StillHere do
  @moduledoc """
  Locks the customer an action is about until its transaction ends, and refuses when there is nobody left to
  change: a customer who was erased, or one whose everything moved to another. A row of a customer's asks the
  same of its customer.

  The customer as it is now is in the changeset's context, as `now`, for the changes that come after this one.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCommerce.Buyers.{Customer, Helpers}

  @erased dgettext_noop("errors", "This person was erased. Nothing is left to change here.")
  @merged dgettext_noop(
            "errors",
            "This customer was merged into another. Open the one who stays."
          )
  @missing dgettext_noop("errors", "This customer is not one of the store.")

  @impl true
  def change(changeset, _opts, _context), do: Changeset.before_action(changeset, &held/1)

  defp held(%{tenant: site_id} = changeset) do
    case changeset |> customer_id() |> List.wrap() |> Helpers.lock(site_id) do
      [customer] -> judged(changeset, customer)
      [] -> refused(changeset, @missing)
    end
  end

  defp judged(changeset, customer) do
    case why_not(customer) do
      nil -> Changeset.set_context(changeset, %{now: customer})
      sentence -> refused(changeset, sentence)
    end
  end

  @doc "Why nothing can be changed about `customer`, or nil when it can."
  @spec why_not(struct()) :: String.t() | nil
  def why_not(%Customer{erased_at: %DateTime{}}), do: @erased
  def why_not(%Customer{merged_into_id: id}) when is_binary(id), do: @merged
  def why_not(%Customer{}), do: nil

  defp refused(changeset, sentence),
    do: Changeset.add_error(changeset, InvalidChanges.exception(fields: [:id], message: sentence))

  defp customer_id(%{resource: Customer, data: %{id: id}}), do: id
  defp customer_id(changeset), do: Changeset.get_attribute(changeset, :customer_id)
end
