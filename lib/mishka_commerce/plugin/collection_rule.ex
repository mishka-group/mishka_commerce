# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.CollectionRule do
  @moduledoc """
  Something the rule of a collection can look at, of a plugin's own, beside a product's price, options, words, type and
  stock: the stars of its reviews, a season, a supplier.

      defmodule MyShop.Rating do
        use MishkaCommerce.Plugin.CollectionRule,
          key: "my_shop.rating",
          label: "Rating",
          summary: "How many stars the buyers gave a product."

        import Ash.Expr

        @impl true
        def asks(_site_id),
          do: %{kind: :number, min: 1, max: 5, unit: gettext("stars"), ops: [{gettext("is at least"), "at_least"}]}

        @impl true
        def holds("at_least", stars, _site_id),
          do: expr(exists(MyShop.Score, product_id == parent(id) and stars >= ^stars))
      end

  `use MishkaCommerce.Test.CollectionRuleCase, plugin: MyShop.Rating, op: "at_least", value: 4` proves one.

  `holds/3` answers an **Ash expression over `MishkaCommerce.Catalogue.Product`**, never a text of SQL: it is joined with
  the other rules of the collection into one query, each time somebody looks. A value a person typed goes in with `^`. It
  reads nothing itself. The collection holds live products alone, so it need not ask for that.

  `asks/1` may add an `icon` and a `note`, the sentence of the card "What a rule can look at"; without one it is the
  `summary`.

  One that raises, or whose plugin is switched off, fits no product, and the page of the collection says so.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base, MishkaCommerce.Plugin.Condition]

  guardedstruct using: {__MODULE__, :joins} do
  end

  @doc "The event the rules join."
  @spec event() :: String.t()
  def event, do: MishkaCommerce.Events.collections_rules()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: MishkaCommerce.Plugin.joins(event(), opts)
end
