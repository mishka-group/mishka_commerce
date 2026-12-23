# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.CollectionFile do
  @moduledoc """
  The file of the products in a collection, in its order, `/admin/dashboard/commerce/collections/:id/products`. Its id is the
  collection's, and who may read the collection may have it.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    fragments: [MishkaCommerce.Resources.Fragments.HandedFile]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.{Collection, Collections}
  alias MishkaCommerce.Helpers.Csv
  alias MishkaCommerce.Resources.Preparations.HandedFile
  alias MishkaCommerceWeb.Design
  alias MishkaCommerceWeb.Parts.Catalogue.ProductRow

  @most 20_000

  actions do
    read :read do
      primary? true
      prepare {HandedFile, of: Collection}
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

  @doc "The path of the file of a collection."
  @spec path(map()) :: String.t()
  def path(%{id: id}), do: "/admin/dashboard/commerce/collections/#{id}/products"

  @doc "The file itself."
  @spec file(struct()) :: {:ok, map()}
  def file(%{row: %{slug: slug} = collection}) do
    products =
      collection
      |> Collections.query()
      |> Ash.Query.limit(@most)
      |> Ash.Query.load([:listed])
      |> Ash.read!()

    {:ok,
     %{
       body: Csv.text(heads(), products |> Enum.with_index(1) |> Enum.map(&line/1)),
       filename: "collection-#{Csv.name(slug)}.csv",
       content_type: "text/csv; charset=utf-8"
     }}
  end

  defp heads do
    [
      gettext("Place"),
      gettext("Id"),
      gettext("Name"),
      gettext("Status"),
      gettext("Price from"),
      gettext("Price to"),
      gettext("Currency"),
      gettext("To sell")
    ]
  end

  defp line({%{id: id, status: status, listed: listed} = product, place}) do
    [
      place,
      id,
      ProductRow.name(product),
      Design.entry(:product, status).label,
      amount(listed.from),
      amount(listed.to),
      listed.currency,
      listed.units
    ]
  end

  defp amount(nil), do: nil
  defp amount(%Money{} = money), do: Amount.plain(money)
end
