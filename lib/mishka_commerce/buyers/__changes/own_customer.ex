# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Changes.OwnCustomer do
  @moduledoc """
  Writes a new row to the signed-in buyer's own customer, read off their account. No id of a customer is taken
  from the buyer, so none can be somebody else's. One with no customer in the store is refused:
  `MishkaCommerce.Buyers.open_account/2` makes theirs once their email is proven.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCommerce.Buyers.Customer

  @none dgettext_noop("errors", "Confirm your email first, and your account is ready.")

  @impl true
  def change(changeset, _opts, %{actor: actor}) do
    case own(actor, changeset.tenant) do
      {:ok, %{id: id}} ->
        Changeset.force_change_attribute(changeset, :customer_id, id)

      _nobody ->
        Changeset.add_error(changeset, InvalidChanges.exception(fields: [:id], message: @none))
    end
  end

  defp own(%{id: _id} = actor, site_id) when is_binary(site_id),
    do:
      Ash.read_one(Customer,
        action: :my_profile,
        actor: actor,
        tenant: site_id,
        not_found_error?: false
      )

  defp own(_visitor, _site_id), do: {:ok, nil}
end
