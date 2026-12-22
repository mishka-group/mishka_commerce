# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.CodeFile do
  @moduledoc """
  The file of a discount's many codes, `/admin/dashboard/commerce/discounts/:id/codes`: a line for each, with an empty
  column for who got it. Its id is the discount's, and who may read the discount may have it.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    fragments: [MishkaCommerce.Resources.Fragments.HandedFile]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Helpers.Csv
  alias MishkaCommerce.Offers.Discount
  alias MishkaCommerce.Resources.Preparations.HandedFile
  alias MishkaCommerceWeb.Shared.StoreName

  actions do
    read :read do
      primary? true
      prepare {HandedFile, of: Discount}
    end
  end

  policies do
    policy always() do
      authorize_if {AccessPermissions,
                    permissions: [
                      "admin:dashboard:commerce:discount",
                      "admin:api:commerce:discount"
                    ]}
    end
  end

  @doc "The path of the file of a discount."
  @spec path(map()) :: String.t()
  def path(%{id: id}), do: "/admin/dashboard/commerce/discounts/#{id}/codes"

  @doc "The file itself. A discount with no such codes has none, and one whose codes are still being made has none yet."
  @spec file(struct()) :: {:ok, map()} | :none
  def file(%{row: %{codes_waiting: waiting}}) when waiting > 0, do: :none

  def file(%{row: %{id: id, site_id: site_id}}) do
    case MishkaCommerce.discount_codes!(id, tenant: site_id, authorize?: false) do
      [] ->
        :none

      [%{batch: prefix} | _others] = codes ->
        {:ok,
         %{
           body: Csv.text(heads(), Enum.map(codes, &[&1.code, used(&1), ""])),
           filename: "#{Csv.name(prefix)}-codes-#{Csv.name(StoreName.of(site_id) || "")}.csv",
           content_type: "text/csv; charset=utf-8"
         }}
    end
  end

  defp heads, do: [gettext("Code"), gettext("Used"), gettext("Who got it")]

  defp used(%{uses_count: 0}), do: gettext("no")
  defp used(_used), do: gettext("yes")
end
