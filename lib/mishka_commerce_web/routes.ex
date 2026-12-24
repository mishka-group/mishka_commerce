# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Routes do
  @moduledoc """
  Commerce's routes, each area's own folded (`c:MishkaCommerce.Area.routes/1`), which the CMS mounts
  with `MishkaCmsCore.ExtensionRouter`.

  No page of the shop is a `:live` route of `:public`: a visitor's page is a CMS page, made of Commerce's
  components (ADR 0066).
  """

  @behaviour MishkaCmsCore.ExtensionRouter

  alias MishkaCommerce.Areas

  @impl true
  def routes(type), do: Areas.routes(type)
end
