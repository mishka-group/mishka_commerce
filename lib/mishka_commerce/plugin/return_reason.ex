# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.ReturnReason do
  @moduledoc """
  A reason to send something back (`commerce:returns:reasons`), as a buyer picks it:

      defmodule MyShop.TooLoud do
        use MishkaCommerce.Plugin.ReturnReason,
          key: "my_shop.too_loud",
          label: "It is too loud",
          summary: "For headphones and speakers.",
          icon: "bell"
      end

  With `faulty: true` the store is at fault: what comes back is written off, the store pays the way back, and the buyer gets the
  postage of the first parcel too. With `refuse/2` it can also say no to a line, in a sentence the buyer reads.

  A plugin that fails to answer refuses nothing.

  `MishkaCommerce.Test.ReturnKindCase` proves one.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}

  guardedstruct using: {__MODULE__, :joins} do
    field :icon, String.t(), default: "undo", doc: "The icon beside it."

    field :buyer_text, String.t(),
      doc: "What the buyer picks, where it is said in other words than to the store."

    field :tone, atom(),
      default: :info,
      derives: "validate(enum=Atom[ok::warn::bad::info::mute::blue])",
      doc: "The colour of its bar and its icon."

    field :faulty, boolean(),
      default: false,
      derives: "validate(boolean)",
      doc: "Whether the thing was broken or wrong, so it is written off and the store pays."

    callback :refuse, [line :: map(), site_id :: String.t()], String.t() | nil,
      doc:
        "Why this line cannot come back for this reason, or nil. `line` is `%{order_id:, product_id:, variant_id:, quantity:, days:}`.",
      optional: true
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.returns_reasons()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
