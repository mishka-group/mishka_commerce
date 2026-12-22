# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.SegmentFile do
  @moduledoc """
  The file of who is in a segment now and agreed to email, `/admin/dashboard/commerce/segments/:id/buyers`. Nobody who
  did not agree is in it, and everybody who did is, however many: they are read a thousand at a time. Its id is the segment's, and who may read the segment may have it.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    fragments: [MishkaCommerce.Resources.Fragments.HandedFile]

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Buyers.{Segment, Segments}
  alias MishkaCommerce.Helpers.Csv
  alias MishkaCommerce.Resources.Preparations.HandedFile

  @at_once 1_000

  actions do
    read :read do
      primary? true
      prepare {HandedFile, of: Segment}
    end
  end

  policies do
    policy always() do
      authorize_if {AccessPermissions,
                    permissions: [
                      "admin:dashboard:commerce:customer",
                      "admin:api:commerce:customer"
                    ]}
    end
  end

  @doc "The path of the file of a segment."
  @spec path(map()) :: String.t()
  def path(%{id: id}), do: "/admin/dashboard/commerce/segments/#{id}/buyers"

  @doc "The file itself."
  @spec file(struct()) :: {:ok, map()}
  def file(%{row: %{name: name, conditions: conditions, site_id: site_id}}) do
    buyers =
      conditions
      |> Segments.query(site_id)
      |> Ash.Query.filter(takes_emails)
      |> Ash.Query.select([:name, :email, :language])
      |> Ash.Query.sort(inserted_at: :asc, id: :asc)
      |> Ash.stream!(batch_size: @at_once)
      |> Stream.map(&[&1.name, &1.email, &1.language])

    {:ok,
     %{
       body: Csv.text(heads(), buyers),
       filename: "segment-#{Csv.name(name)}.csv",
       content_type: "text/csv; charset=utf-8"
     }}
  end

  defp heads, do: [gettext("Name"), gettext("Email"), gettext("Language")]
end
