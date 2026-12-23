# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.CollectionsFile do
  @moduledoc """
  The file of every collection a person may read, `/admin/dashboard/commerce/collections/export/:id`: of their own store, or
  of all stores for a master there. Its id is the person's own, so an address handed on to somebody else gives nothing.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    fragments: [MishkaCommerce.Resources.Fragments.HandedFile]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Catalogue.{Collection, Collections}
  alias MishkaCommerce.Catalogue.Preparations.OwnFile
  alias MishkaCommerce.Helpers.{Csv, Reader}
  alias MishkaCommerceWeb.Parts.Catalogue.CollectionCards
  alias MishkaCommerceWeb.Shared.StoreName

  @most 5_000

  actions do
    read :read do
      primary? true
      prepare OwnFile
    end
  end

  policies do
    policy always() do
      authorize_if {AccessPermissions,
                    permissions: [
                      "admin:dashboard:commerce:catalogue",
                      "admin:api:commerce:catalogue"
                    ]}
    end
  end

  @doc "The path of the file for `user`."
  @spec path(map()) :: String.t()
  def path(%{id: id}), do: "/admin/dashboard/commerce/collections/export/#{id}"

  @doc "The file itself."
  @spec file(struct()) :: {:ok, map()}
  def file(%{row: %{site_id: site_id} = user}) do
    collections =
      Collection
      |> Ash.Query.for_read(Reader.action(site_id, :list, :master_list), %{}, Reader.opts(user))
      |> Ash.Query.sort(inserted_at: :asc, id: :asc)
      |> Ash.Query.limit(@most)
      |> Ash.Query.load([:listed])
      |> Ash.read!()

    {:ok,
     %{
       body: Csv.text(heads(), Enum.map(collections, &line/1)),
       filename: "collections-#{Date.to_iso8601(Date.utc_today())}.csv",
       content_type: "text/csv; charset=utf-8"
     }}
  end

  defp heads do
    [
      gettext("Store"),
      gettext("Handle"),
      gettext("Name"),
      gettext("Kind"),
      gettext("Rules"),
      gettext("Products"),
      gettext("Shown in the shop")
    ]
  end

  defp every(collection, which) do
    {:exact, count} = Collections.count(collection, which, :every)
    count
  end

  defp line(collection) do
    [
      StoreName.of(collection.site_id),
      collection.slug,
      collection.name,
      CollectionCards.kind_pill(collection).label,
      CollectionCards.rules(collection),
      every(collection, :all),
      every(collection, :shown)
    ]
  end
end
