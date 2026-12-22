# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Validations.RoomForOne do
  @moduledoc "A customer has twenty addresses at most, so nobody fills the store's database with them."

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset

  @most 20

  @impl true
  def validate(%{resource: resource, tenant: site_id} = changeset, _opts, _context) do
    case Changeset.get_attribute(changeset, :customer_id) do
      nil -> :ok
      customer_id -> judged(resource, customer_id, site_id)
    end
  end

  defp judged(resource, customer_id, site_id) do
    held =
      resource
      |> Ash.Query.filter(customer_id == ^customer_id)
      |> Ash.count!(tenant: site_id, authorize?: false)

    case held < @most do
      true ->
        :ok

      false ->
        {:error,
         field: :line1, message: dgettext_noop("errors", "is one too many: there are 20 at most")}
    end
  end
end
