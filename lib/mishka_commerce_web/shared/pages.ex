# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.Pages do
  @moduledoc """
  The address of another page of Commerce, or nothing while its lane is not there, so no page draws a button that
  leads nowhere:

      Pages.path("/commerce/products/:id/edit", id: product.id)
      #=> "/admin/dashboard/commerce/products/0199.../edit"

  A route is known by the path its area gives it (`c:MishkaCommerce.Area.routes/1`).
  """

  alias MishkaCommerce.Areas

  @admin "/admin/dashboard"

  @doc "The address of the admin page `route` with its `params`, or nothing when no area has it."
  @spec path(String.t(), keyword()) :: String.t() | nil
  def path(route, params \\ []) do
    if Enum.any?(Areas.routes(:admin), &(elem(&1, 1) == route)),
      do: @admin <> filled(route, params)
  end

  defp filled(route, params) do
    Enum.reduce(params, route, fn {name, value}, path ->
      String.replace(path, ":#{name}", to_string(value))
    end)
  end
end
