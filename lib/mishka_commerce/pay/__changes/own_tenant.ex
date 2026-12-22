# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Changes.OwnTenant do
  @moduledoc """
  A sync writes only into the store its provider keys belong to: the `:tenant` it is given has to be a name of
  the same store as the Ash tenant (`MishkaCommerce.Pay.Tenant`). Anything else is refused before the provider
  is asked, so no action copies one store's payment into another's. It also writes `key_set`, where the
  resource has one, and notes when the provider was asked (`ProviderFacts`).
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias Ash.Resource.Info
  alias MishkaCommerce.Pay.Tenant

  @impl true
  def change(changeset, _opts, _context) do
    named = Changeset.get_argument(changeset, :tenant)

    with {:ok, %{site_id: site_id, key_set: key_set}} <- Tenant.parse(named),
         ^site_id <- Tenant.site_id(changeset.tenant) do
      changeset |> Changeset.put_context(:asked_at, DateTime.utc_now()) |> key_set(key_set)
    else
      _another_store -> Changeset.add_error(changeset, refused())
    end
  end

  defp key_set(changeset, key_set) do
    case Info.attribute(changeset.resource, :key_set) do
      nil -> changeset
      _attribute -> Changeset.force_change_attribute(changeset, :key_set, key_set)
    end
  end

  defp refused do
    Ash.Error.Changes.InvalidArgument.exception(
      field: :tenant,
      message: gettext("These payment keys are of another store.")
    )
  end
end
