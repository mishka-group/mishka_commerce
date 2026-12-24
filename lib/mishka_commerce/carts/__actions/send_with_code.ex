# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Actions.SendWithCode do
  @moduledoc "Sends the reminder of the cart of `MishkaCommerce.Carts.CodeForm` with the code that was chosen, as the person who sent the form. A refusal is said on the field."

  use Ash.Resource.ManualCreate

  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerceWeb.Shared.Refusal

  @impl true
  def create(%{attributes: %{about: id, store: store} = facts} = changeset, _opts, %{actor: actor}) do
    scope = Reader.acting(actor, store)

    with {:ok, cart} <- MishkaCommerce.get_cart(id, scope),
         {:ok, _reminded} <- MishkaCommerce.remind_cart(cart, facts[:code], scope) do
      {:ok, struct(changeset.resource, Map.put(facts, :id, Ash.UUID.generate()))}
    else
      {:error, error} ->
        {:error, InvalidAttribute.exception(field: :code, message: Refusal.sentence(error))}
    end
  end
end
