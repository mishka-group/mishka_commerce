# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.Address do
  @moduledoc """
  Gives a new collection its address, from its name in the main language of the site. An address that a deleted
  collection had is not given again, so that one can come back.
  """

  use Ash.Resource.Change

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.Collection
  alias MishkaCommerce.Catalogue.Helpers.Address

  @impl true
  def change(changeset, _opts, _context), do: Changeset.before_action(changeset, &addressed/1)

  defp addressed(changeset) do
    site_id = changeset.tenant || Changeset.get_attribute(changeset, :site_id)
    slug = changeset |> Changeset.get_attribute(:name) |> made(site_id)
    taken = taken(slug, site_id)

    Changeset.force_change_attribute(changeset, :slug, Address.free(slug, &(&1 in taken)))
  end

  defp made(name, site_id) do
    case Address.slug(name, hd(Languages.site(site_id)), site_id) do
      {:ok, slug} -> slug
      {:error, _no_letter_it_knows} -> "collection"
    end
  end

  defp taken(slug, site_id) do
    wanted = [slug | Address.numbered(slug)]

    Collection
    |> Ash.Query.filter(slug in ^wanted)
    |> Ash.Query.select([:slug])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(& &1.slug)
  end
end
