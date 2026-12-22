# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Factory do
  @moduledoc """
  The rows a test starts from, made through the resource's own actions as the system, so no row is one
  Commerce could not have made itself:

      create!(world, MishkaCommerce.Catalogue.Product, %{name: unique("Mug")})

  A test whose subject is the action itself (its policy, its validation) calls the domain instead, as a
  person of the store.
  """

  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.World

  @doc """
  A row of `resource` in the world's current store, or in `store`. `action:` names the create action,
  its primary one when left out; `actor:` is who the store's history names.
  """
  @spec create!(World.t() | Test.store(), Ash.Resource.t(), map(), keyword()) ::
          Ash.Resource.Record.t()
  def create!(store, resource, attrs \\ %{}, opts \\ []) do
    action = Keyword.get_lazy(opts, :action, fn -> primary!(resource) end)

    resource
    |> Ash.Changeset.for_create(action, attrs,
      tenant: site_id(store),
      actor: opts[:actor],
      authorize?: false
    )
    |> Ash.create!()
  end

  defp primary!(resource), do: Ash.Resource.Info.primary_action!(resource, :create).name

  defp site_id(%World{} = world), do: World.store(world).site.id
  defp site_id(%{site: %{id: id}}), do: id

  @doc ~s|`text` with a number no other test of the run has: `unique("Mug")` is `"Mug 4711"`.|
  @spec unique(String.t()) :: String.t()
  def unique(text), do: "#{text} #{System.unique_integer([:positive, :monotonic])}"
end
