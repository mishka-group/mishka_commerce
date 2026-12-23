# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.Tag do
  @moduledoc """
  A plugin that tells another company of a visit, such as a tool that counts visitors or a network of ads
  (`commerce:storefront:tags`).

      defmodule MyShop.Analytics do
        use MishkaCommerce.Plugin.Tag,
          key: "my_shop.analytics",
          label: "Analytics",
          summary: "Counts the visits with the analytics of My Shop.",
          purpose: "analytics"

        @impl true
        def script(%{site_id: site_id}),
          do: %{src: "https://stats.example.com/tag.js", data: %{"store" => MyShop.store_key(site_id)}}
      end

  `script/1` answers what the page loads: a script by its address, with its `data-` attributes. Never a text to run, so no tag
  can write code in the page of a shop.

  **A tag never loads before the visitor said yes to its `purpose`.** The CMS keeps no such answer yet, so no tag loads at all
  (`MishkaCommerce.Storefront.Tags`): a plugin of this kind is listed on the page Storefront and waits.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}

  guardedstruct using: {__MODULE__, :joins} do
    field :purpose, String.t(),
      enforce: true,
      derives: "validate(string, enum=String[analytics::marketing])",
      doc: "What the visitor is asked about: `analytics` or `marketing`."

    callback :script,
             [page :: %{site_id: String.t(), kind: String.t() | nil, id: String.t() | nil}],
             %{src: String.t(), data: %{String.t() => String.t()}} | nil,
             doc: "What a page loads, nil for a page it does not follow."
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.storefront_tags()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
