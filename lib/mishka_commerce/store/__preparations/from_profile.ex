# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Preparations.FromProfile do
  @moduledoc """
  Reads a form that changes one fact of the store's profile (`MishkaCommerce.Store.NumbersForm`,
  `MishkaCommerce.Store.CurrencyForm`) from the profile, as the person who opens it. The form's row has the
  profile's id and version, so a save over somebody else's is found (`MishkaCommerce.Store.Changes.ToProfile`).
  """

  use Ash.Resource.Preparation

  alias Ash.DataLayer.Simple
  alias Ash.Resource.Info
  alias MishkaCommerce.Helpers.FormStore

  @impl true
  def prepare(%{resource: resource} = query, _opts, %{actor: actor}) do
    with %{} <- actor,
         {:ok, site_id} when is_binary(site_id) <- FormStore.of(query.tenant, actor),
         {:ok, profile} <- MishkaCommerce.store_profile(tenant: site_id, actor: actor) do
      facts = Map.take(profile, resource |> Info.attributes() |> Enum.map(& &1.name))
      Simple.set_data(query, [struct(resource, facts)])
    else
      _no_store_of_theirs -> Simple.set_data(query, [])
    end
  end
end
