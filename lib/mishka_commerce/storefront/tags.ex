# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Tags do
  @moduledoc """
  Scripts of other companies on the pages of a store (`MishkaCommerce.Plugin.Tag`), and which of them a page may load.

  A tag loads only for a visitor who said yes to its purpose. **The CMS asks no visitor yet**, so no page of the shop has an
  answer to give and `allowed/3` is asked by none: a tag is listed on the page Storefront and waits. What will ask it is the
  cookie notice of the CMS, with the purposes the visitor agreed to.
  """

  alias MishkaCommerce.{Failure, Plugins}
  alias MishkaCommerce.Plugin.Tag

  @doc "What the page `page` may load for a visitor who agreed to `purposes`; nothing for one who was not asked."
  @spec allowed(String.t(), %{kind: String.t() | nil, id: String.t() | nil}, [String.t()] | nil) ::
          [
            %{src: String.t(), data: map()}
          ]
  def allowed(_site_id, _page, nil), do: []

  def allowed(site_id, page, purposes) do
    for plugin <- Plugins.all(Tag, site_id),
        plugin.info().purpose in purposes,
        {:ok, %{src: "https://" <> _host} = script} <-
          [Failure.guarded(plugin, :script, [Map.put(page, :site_id, site_id)])],
        do: script
  end
end
