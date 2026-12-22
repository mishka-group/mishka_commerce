# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.DiscountKind do
  @moduledoc """
  A kind of discount of a plugin's own, beside percent, money off, buy some and get some, and free delivery.

      defmodule MyShop.EveryThird do
        use MishkaCommerce.Plugin.DiscountKind,
          key: "my_shop.every_third",
          label: "Every third order",
          summary: "Money off for a buyer who comes back."

        @impl true
        def fields, do: MyShop.EveryThird.Fields

        @impl true
        def words(%{"minor" => minor}, currency), do: "..."

        @impl true
        def take_off(data, lines, currency), do: {:ok, %{...}}
      end

  `use MishkaCommerce.Test.DiscountKindCase, plugin: MyShop.EveryThird, data: %{...}` proves one.

  The form of a discount draws the guarded struct `fields/0` names and keeps its values. Who may use the
  discount, when it runs, its limits and what it goes together with stay Commerce's.

  Its fields ask for no secret, since `take_off/3` calls nobody: a key belongs in the plugin's own settings.

  `take_off/3` is asked many times while a buyer shops, so it is fast and pure: it reads no database and
  writes nothing. It is given the lines the discount is for, each with what is left of its price after an
  automatic discount, and says what to take off which. More than is left of a line is held to it. One that
  raises takes nothing off, and the shop goes on.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.Offers.Cart

  guardedstruct using: {__MODULE__, :joins} do
    callback :fields, [], module() | nil,
      doc: "The guarded_struct of what a seller fills in, or nil for nothing."

    callback :words, [data :: map(), currency :: String.t()], String.t(),
      doc: "What it gives in a few words, for the seller's lists: \"Third order 20% off\"."

    callback :take_off,
             [
               data :: map(),
               lines :: [{Cart.Lines.t(), left :: non_neg_integer()}],
               currency :: String.t()
             ],
             {:ok, %{String.t() => non_neg_integer()}},
             doc: "What comes off each line, by the line's id, in the currency's smallest unit."
  end

  @doc "The event the kinds join."
  @spec event() :: String.t()
  def event, do: MishkaCommerce.Events.discount_kinds()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: MishkaCommerce.Plugin.joins(event(), opts)
end
