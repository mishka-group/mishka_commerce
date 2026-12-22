# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.Texts do
  @moduledoc """
  Something of a store that is written in each language (`commerce:languages:texts`), such as its products or
  the emails it changed. The page Languages and currencies draws one bar for each, and lists what is
  missing.

      defmodule MyShop.GiftTexts do
        use MishkaCommerce.Plugin.Texts,
          key: "my_shop.gifts",
          label: "Gift cards",
          summary: "The words on the gift cards.",
          order: 60

        @impl true
        def counts(site_id, languages), do: ...

        @impl true
        def missing(site_id, language, limit), do: ...
      end

  `counts/2` makes a query or two for each of `languages` and never one for each row, and answers `%{language => {written, all}}`. `missing/3`
  answers at most `limit` maps, the ones to write first at the top:

      %{id: product.id, name: "Mug", what: "Name and description", state: :not_started,
        path: "/admin/dashboard/commerce/products/" <> product.id}

  `state` is `:not_started` or `:partly`, and `path`, which may be `nil`, is where the words are written.
  Both are asked for a person who may see the page, and read the store as the system.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}

  @typedoc "One thing with words that are missing in a language."
  @type gap :: %{
          id: String.t(),
          name: String.t(),
          what: String.t(),
          state: :not_started | :partly,
          path: String.t() | nil
        }

  guardedstruct using: {__MODULE__, :joins} do
    field :order, integer(),
      default: 100,
      derives: "validate(integer)",
      doc: "Where its bar stands among the others, low first."

    callback :counts,
             [site_id :: String.t(), languages :: [String.t()]],
             %{String.t() => {non_neg_integer(), non_neg_integer()}},
             doc: "How many are written in each language, of how many."

    callback :missing,
             [site_id :: String.t(), language :: String.t(), limit :: pos_integer()],
             [map()],
             doc: "What is not written yet in a language, `t:gap/0` each."
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.languages_texts()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
