# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.Block do
  @moduledoc """
  A plugin that brings a block of its own to the page builder, such as a size guide or the stars of a review
  (`commerce:storefront:blocks`).

      defmodule MyShop.SizeGuide do
        use MishkaCommerce.Plugin.Block,
          key: "my_shop.size_guide",
          label: "Size guide",
          summary: "Says how to find the right size.",
          icon: "layers",
          component: "my-shop-size-guide"

        @impl true
        def source do
          %{
            attrs: [%{name: "text", type: "string", default: "Measure around your chest.", doc: "What it says."}],
            template: ~S|<p class="text-body dark:text-body-dark">{@text}</p>|
          }
        end
      end

  `source/0` is a component of the CMS: its `template` in HEEx, and what it needs of `attrs`, `slots` and `helpers`, each as
  the blocks of Commerce have them in `priv/kit_src/`. With `visitor: true` it is given what a page knows of the visitor.

  Commerce writes the component to a site that has the plugin on: as the store is set up, and from the page Storefront. One a
  person edited is never written over. **While the plugin is off the block draws nothing**, wherever it was dropped, and the
  page Storefront does not list it.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}

  guardedstruct using: {__MODULE__, :joins} do
    field :component, String.t(),
      enforce: true,
      derives: "validate(string, regex=^[a-z][a-z0-9-]{2,79}$)",
      doc: "The name of the component, with a prefix of the plugin's own."

    field :icon, String.t(), default: "puzzle", doc: "Its icon on the page Storefront."

    callback :source, [], map(),
      doc:
        "The component: `template`, and `attrs`, `slots`, `helpers` and `visitor` when it has them."
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.storefront_blocks()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
