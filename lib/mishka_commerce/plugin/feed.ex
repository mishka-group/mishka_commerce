# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.Feed do
  @moduledoc """
  A plugin that writes a feed: a file of the products of the shop another service reads by its address
  (`commerce:storefront:feeds`).

      defmodule MyShop.PriceList do
        use MishkaCommerce.Plugin.Feed,
          key: "my_shop.price_list",
          label: "Price list",
          summary: "Every product with its price, a line each.",
          extension: "csv",
          content_type: "text/csv"

        @impl true
        def entry(%{sku: nil}), do: {:skip, :no_sku}
        def entry(thing), do: {:ok, [thing.sku, ",", thing.price, "\\n"]}
      end

  Commerce reads the products, as anybody who is signed out, a thousand at a time, and asks `entry/1` for each: a
  `t:MishkaCommerce.Storefront.Thing.t/0`, one a variant. `open/1` and `close/1` write what comes before the first and after the
  last. **Give text that is safe in its format**: a name may hold any letter. `{:skip, reason}` leaves one out; `:no_photo`,
  `:no_price`, `:no_barcode` and `:no_sku` are counted with words on the page Storefront, any other is told as "other".

  It is built each hour, after the products changed and when a person asks, kept as it was built, and served at
  `/commerce/feed/<key>`. One that fails keeps the last file that was good.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}
  alias MishkaCommerce.Storefront.Thing

  guardedstruct using: {__MODULE__, :joins} do
    field :extension, String.t(),
      enforce: true,
      derives: "validate(string, regex=^[a-z0-9]{2,5}$)",
      doc: "Of the file, such as `xml`."

    field :content_type, String.t(),
      enforce: true,
      derives: "validate(string, not_empty)",
      doc: "The file is always UTF-8."

    callback :entry, [thing :: Thing.t()], {:ok, iodata()} | {:skip, atom()},
      doc: "A variant as the feed writes it, or why it is left out."

    callback :open, [store :: map()], iodata(),
      doc: "What comes first. `store` is `%{name:, url:, language:, currency:}`.",
      optional: true

    callback :close, [store :: map()], iodata(), doc: "What comes last.", optional: true
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.storefront_feeds()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
