# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.SearchSource do
  @moduledoc """
  A plugin that searches the shop in place of Commerce, such as one with a search service of its own
  (`commerce:storefront:search`).

      defmodule MyShop.FastSearch do
        use MishkaCommerce.Plugin.SearchSource,
          key: "my_shop.fast_search",
          label: "Fast search",
          summary: "Finds products with the search service of My Shop."

        @impl true
        def search(%{words: words, language: language, limit: limit}, site_id),
          do: {:ok, MyShop.Index.ids(site_id, words, language, limit)}
      end

  It answers the ids of products, the best first, or `:pass`, and then the next plugin is asked and Commerce at the end. What it
  answers is **read again as the visitor**: a draft, a product of another store or one that is gone is left out, and
  the filters and the pages go over the rest. It has a second (`limit/0` of `MishkaCommerce.Storefront.SearchSources`); one that
  fails or takes longer is passed over, so a buyer always gets an answer.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}

  guardedstruct using: {__MODULE__, :joins} do
    callback :search,
             [
               asked :: %{words: String.t(), language: String.t(), limit: pos_integer()},
               site_id :: String.t()
             ],
             {:ok, [String.t()]} | :pass,
             doc: "The products with these words, the best first."
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.storefront_search()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
