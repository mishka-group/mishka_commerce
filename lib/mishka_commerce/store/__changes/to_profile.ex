# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Changes.ToProfile do
  @moduledoc """
  Saves a form that changes one fact of the store's profile, through the profile's own action
  (`action: :renumber`), as the person who presses Save:

      update :save do
        accept [:order_prefix]
        manual {ToProfile, action: :renumber}
      end

  The profile is given the version the form was opened with, so a save over a newer one is the
  `Ash.Error.Changes.StaleRecord` the form shows as "Somebody else saved this"
  (`MishkaCommerceWeb.FormTemplates.Meanwhile`).
  """

  use Ash.Resource.ManualUpdate

  alias Ash.Changeset
  alias Ash.Resource.Info
  alias MishkaCommerce.Helpers.FormStore

  @impl true
  def update(%{data: %{version: version}} = changeset, opts, %{actor: actor})
      when is_map(actor) do
    with {:ok, site_id} when is_binary(site_id) <- FormStore.of(changeset.tenant, actor),
         {:ok, profile} <- MishkaCommerce.store_profile(tenant: site_id, actor: actor),
         {:ok, saved} <- save(%{profile | version: version}, changeset, opts[:action], actor) do
      names = changeset.resource |> Info.attributes() |> Enum.map(& &1.name)
      {:ok, struct(changeset.data, Map.take(saved, names))}
    else
      {:error, error} -> {:error, error}
      _no_store_of_theirs -> {:error, Ash.Error.Forbidden.exception([])}
    end
  end

  def update(_changeset, _opts, _context), do: {:error, Ash.Error.Forbidden.exception([])}

  defp save(profile, changeset, action, actor) do
    profile
    |> Changeset.for_update(action, changeset.attributes, actor: actor, tenant: profile.site_id)
    |> Ash.update()
  end
end
