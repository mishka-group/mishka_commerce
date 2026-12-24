# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.RulePart do
  @moduledoc """
  A part of a rule of a plugin's own (`MishkaCommerce.Custom.Rule`): something its "if" can look at, or something its "then" can do.

      defmodule MyShop.TellKitchen do
        use MishkaCommerce.Plugin.RulePart,
          part: :step,
          key: "my_shop.tell_kitchen",
          label: "Tell the kitchen",
          summary: "Prints the order in the kitchen."

        @impl true
        def asks(_site_id), do: %{kind: :text}

        @impl true
        def run(printer, %{order: order}, site_id) do
          case MyShop.Kitchen.print(order.number, printer, site_id) do
            :ok -> :ok
            :no_paper -> {:error, "The printer has no paper."}
          end
        end
      end

  `part: :condition` has `holds/3` instead of `run/3`: an **Ash expression over `MishkaCommerce.Orders.Order`** (or, with
  `about: :product`, over `MishkaCommerce.Catalogue.Product`), never a text of SQL. A value a person typed goes in with `^`.

  `use MishkaCommerce.Test.RulePartCase, plugin: MyShop.TellKitchen, value: "Hot side"` proves one.

  ## What a step keeps

  It runs in a job, after the transaction of what happened, with no person: nobody waits for it. It may be asked once more for the
  same run when the server stopped in the middle, so `about.run_id` is what it does a thing once by. A sentence it answers with
  `:error` is what the seller reads, and they can try the run again. What it changes in Commerce starts no other rule when it passes
  `context: about.context` to the action.

  With the plugin off, a condition of it holds for nothing and a step of it fails with a sentence, so a rule never does half of what it
  says in silence.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  guardedstruct using: {__MODULE__, :joins} do
    field :part, atom(),
      enforce: true,
      derives: "validate(enum=Atom[condition::step])",
      doc: "Whether it is asked (`:condition`) or done (`:step`)."

    field :about, atom(),
      default: :order,
      derives: "validate(enum=Atom[order::product])",
      doc: "What the rules it is for are about."

    field :icon, String.t(),
      default: "puzzle",
      derives: "validate(string, regex=^[a-z][a-z0-9-]{0,79}$)",
      doc: "The icon of the part: one of Commerce's, or a class of the core's icon library."

    field :needs, atom(),
      derives: "validate(enum=Atom[order_move::order_cancel::refund::customer::stock])",
      doc:
        "The permission of the shop a person needs who puts it in a rule, beside the one of the orders or the products. A condition about the buyer needs `:customer`. A step of an order needs `:order_move` when it says nothing."

    callback :asks, [site_id :: String.t()], map(),
      doc:
        "What a seller fills in: `kind` (`:number`, `:money`, `:text`, `:choice`, `:none`) with its `ops`, `choices`, `unit`, `min`, `max` and `decimals`, as `MishkaCommerceWeb.FieldTypes.RuleRows` takes them."

    callback :holds, [op :: String.t() | nil, value :: term(), site_id :: String.t()], term(),
      optional: true,
      doc: "For a condition: the Ash expression that is true for a record that fits."

    callback :run,
             [value :: term(), about :: map(), site_id :: String.t()],
             :ok | {:error, String.t()},
             optional: true,
             doc:
               "For a step: does it. `about` has `run_id`, `rule` (its name), `event`, `context`, and `order` (`MishkaCommerce.Orders.Facts`) or `product` and `variant_id`."
  end

  @doc "The event the parts join."
  @spec event() :: String.t()
  def event, do: MishkaCommerce.Events.rules_parts()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: MishkaCommerce.Plugin.joins(event(), opts)
end
