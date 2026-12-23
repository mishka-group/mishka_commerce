# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.Palette do
  @moduledoc """
  The colours of a store's tiles: what a product nobody gave a colour gets one of, and what a seller is offered beside the
  colour control of the product editor.

      defmodule MyShop.Autumn do
        use MishkaCommerce.Plugin.Palette,
          key: "my_shop.autumn",
          label: "Autumn colours",
          summary: "Gives the products of the store the colours of the season."

        @impl true
        def colors(_site_id), do: ["#c98a6b", "#8f6b4a", "#d8c49a"]
      end

  A product keeps the same colour as long as the list stays the same. The first plugin that is on answers, up to 24 colours
  as `#rrggbb`. What is no colour is left out, and with none left the store has Commerce's own.

  It is asked while a page is drawn, so it reads nothing.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}

  guardedstruct using: {__MODULE__, :joins} do
    callback :colors, [site_id :: String.t() | nil], [String.t()],
      doc: "The colours, each `#` and six digits."
  end

  @doc "The event the palettes join."
  @spec event() :: String.t()
  def event, do: Events.product_edit_palettes()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
