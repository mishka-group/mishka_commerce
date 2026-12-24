# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Rights do
  @moduledoc """
  What an API key of a store may do (`MishkaCommerce.Extend.ApiKey`). A key has only the rights it was made with, never more than
  reading and changing the records named here, and **never more than the person who made it holds** (ADR 0081). That is asked when it is
  made and each time it is used, so a right that is taken from a person is gone from their keys that moment.

  A permission of the dashboard counts and so does the one of the admin API, since a key is neither.

  | A right | takes the permissions (`MishkaCommerce.Permissions`) |
  |---|---|
  | `orders:read` | `order` |
  | `orders:write` | `order`, `order_move`, `order_place` and `order_cancel`: all it can do to one |
  | `products:read`, `products:write` | `catalogue` |
  | `stock:write` | `stock` |
  | `customers:read` | `customer` |
  | `payouts:read` | `payout` |
  | `webhooks:write` | `developer` |
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.{AdminSite, User}
  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Permissions

  require Ash.Query

  # {right, the permissions it takes, all of them}
  @needs [
    {"orders:read", [:order]},
    {"orders:write", [:order, :order_move, :order_place, :order_cancel]},
    {"products:read", [:catalogue]},
    {"products:write", [:catalogue]},
    {"stock:write", [:stock]},
    {"customers:read", [:customer]},
    {"payouts:read", [:payout]},
    {"webhooks:write", [:developer]}
  ]

  @surfaces [%{}, %{shared: %{admin_surface: :api}}]
  @rights Enum.map(@needs, &elem(&1, 0))

  @doc "Every right, the reading ones of a thing before its changing ones."
  @spec all() :: [String.t()]
  def all, do: @rights

  @doc "The rights `person` may give to a key of the store `site_id`: those whose permissions they hold there. Nobody holds none."
  @spec held(map() | nil, String.t() | nil) :: [String.t()]
  def held(person, site_id) do
    if of_store?(person, site_id),
      do: for({right, areas} <- @needs, Enum.all?(areas, &may?(person, &1)), do: right),
      else: []
  end

  defp of_store?(nil, _site_id), do: false
  defp of_store?(%{site_id: site_id}, site_id) when is_binary(site_id), do: true
  defp of_store?(person, site_id), do: is_binary(site_id) and AdminSite.master?(person)

  defp may?(person, area) do
    names = Permissions.names(area)
    Enum.any?(@surfaces, &AccessPermissions.match?(person, &1, permissions: names))
  end

  @doc "The accounts of `ids` as they are now with their permissions, by their id. One that is gone is left out."
  @spec people([String.t() | nil]) :: %{String.t() => map()}
  def people(ids) do
    case ids |> Enum.reject(&is_nil/1) |> Enum.uniq() do
      [] ->
        %{}

      ids ->
        User
        |> Ash.Query.filter(id in ^ids)
        |> Ash.Query.load(:permissions)
        |> Ash.read!(authorize?: false, tenant: nil)
        |> Map.new(&{&1.id, &1})
    end
  end

  @doc "Whether the right changes something."
  @spec changes?(String.t()) :: boolean()
  def changes?(right), do: String.ends_with?(right, ":write")

  @doc "The right in the reader's words."
  @spec label(String.t()) :: String.t()
  def label("orders:read"), do: gettext("Read orders")
  def label("orders:write"), do: gettext("Change orders")
  def label("products:read"), do: gettext("Read products")
  def label("products:write"), do: gettext("Change products")
  def label("stock:write"), do: gettext("Change stock")
  def label("customers:read"), do: gettext("Read buyers")
  def label("payouts:read"), do: gettext("Read payouts")
  def label("webhooks:write"), do: gettext("Manage webhooks")
end
