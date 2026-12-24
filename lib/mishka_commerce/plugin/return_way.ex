# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.ReturnWay do
  @moduledoc """
  A way something comes back (`commerce:returns:ways`), such as a drop-off point or a courier who collects it:

      defmodule MyShop.DropOff do
        use MishkaCommerce.Plugin.ReturnWay,
          key: "my_shop.drop_off",
          label: "Drop it at a pickup box",
          summary: "The buyer leaves it in a box near them.",
          buyer_text: "Leave it in any of our boxes. You need no label.",
          icon: "box"
      end

  `comes_back: false` is a way on which nothing travels: the buyer keeps it, and the return goes from the yes straight to the
  money. `labelled: true` says that a parcel is sent, so its postage can be taken off what the buyer gets.

  `MishkaCommerce.Test.ReturnKindCase` proves one.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}

  guardedstruct using: {__MODULE__, :joins} do
    field :icon, String.t(), default: "undo", doc: "The icon beside it."

    field :comes_back, boolean(),
      default: true,
      derives: "validate(boolean)",
      doc: "Whether anything comes back to the store."

    field :labelled, boolean(),
      default: false,
      derives: "validate(boolean)",
      doc: "Whether it is sent as a parcel with a label."

    field :buyer_text, String.t(),
      translate: true,
      derives: "validate(string, max_len=400)",
      doc: "What the buyer does, once the store said yes."

    callback :offered?, [site_id :: String.t()], boolean(),
      doc: "Whether the store offers it now. Always, when not given.",
      optional: true
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.returns_ways()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
