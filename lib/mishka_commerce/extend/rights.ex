# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Rights do
  @moduledoc """
  What an API key of a store may do (`MishkaCommerce.Extend.ApiKey`). A key has only the rights it was made with, and never
  more than reading and changing the records named here.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  @rights [
    "orders:read",
    "orders:write",
    "products:read",
    "products:write",
    "stock:write",
    "customers:read",
    "payouts:read",
    "webhooks:write"
  ]

  @doc "Every right, the reading ones of a thing before its changing ones."
  @spec all() :: [String.t()]
  def all, do: @rights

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
