# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Changes.SaveTaxNumber do
  @moduledoc """
  Saves a `MishkaCommerce.Buyers.TaxForm` through the customer's own action, as the person who sent it. It is
  refused when somebody changed the customer after the form was opened.
  """

  use Ash.Resource.ManualCreate
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Error.Changes.{InvalidAttribute, StaleRecord}

  @impl true
  def create(changeset, _opts, %{actor: actor, tenant: tenant}) do
    %{customer_id: id, version: version} = changeset.attributes
    number = changeset.attributes[:tax_number]
    opts = [actor: actor, tenant: tenant]

    with {:ok, customer} <- MishkaCommerce.get_customer(id, opts),
         {:ok, saved} <-
           MishkaCommerce.set_customer_tax_number(%{customer | version: version}, number, opts) do
      {:ok,
       struct(changeset.resource,
         id: Ash.UUID.generate(),
         customer_id: id,
         tax_number: saved.tax_number,
         version: saved.version
       )}
    else
      {:error, error} -> {:error, worded(error)}
    end
  end

  defp worded(%{errors: errors} = error) do
    case Enum.any?(errors, &is_struct(&1, StaleRecord)) do
      true ->
        InvalidAttribute.exception(
          field: :tax_number,
          message:
            dgettext_noop(
              "errors",
              "was not saved: somebody else changed this customer meanwhile. Close this and open it again."
            )
        )

      false ->
        error
    end
  end

  defp worded(error), do: error
end
