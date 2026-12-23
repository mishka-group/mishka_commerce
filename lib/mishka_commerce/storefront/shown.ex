# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Shown do
  @moduledoc """
  Asks the plugins of a store whether a product may be shown (`commerce:product:before_show`), wherever it would be: on its page, in
  a list, a search, a feed and the sitemap. One that refuses keeps it back everywhere, so no list names what its page hides.

  With no plugin on the question it costs nothing. A count of a list still counts what a plugin keeps back.
  """

  alias MishkaCommerce.{Events, PluginRun}
  alias MishkaCommerce.Storefront.Visitor

  @doc "The products that may be shown to this visitor, in their order."
  @spec keep([struct()], Visitor.t()) :: [struct()]
  def keep(products, %{actor: actor, site_id: site_id}), do: keep(products, site_id, actor)

  @doc "The same for whoever is no visitor of a page: a feed and the sitemap, read by anybody."
  @spec keep([struct()], String.t(), struct() | nil) :: [struct()]
  def keep(products, site_id, actor), do: Enum.filter(products, &shown?(&1, site_id, actor))

  defp shown?(product, site_id, actor) do
    match?(
      {:ok, _payload},
      PluginRun.ask(Events.product_before_show(), %{product: product, actor: actor}, site_id)
    )
  end
end
