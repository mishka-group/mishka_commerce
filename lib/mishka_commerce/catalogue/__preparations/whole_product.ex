# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Preparations.WholeProduct do
  @moduledoc """
  Reads a product with everything its own page and its editor show, each part as its page draws it. It is the same number of
  queries whatever the product has.
  """

  use Ash.Resource.Preparation

  @load [
    :listed,
    :is_set,
    :collections,
    :language_states,
    :texts,
    options: [:swatches],
    photos: [:picture],
    variants: [:listed],
    parts: [:makes, part_variant: [:listed]],
    related: [related_product: [:listed]]
  ]

  @doc "What is read with the product."
  @spec loads() :: [atom() | {atom(), term()}]
  def loads, do: @load

  @impl true
  def prepare(query, _opts, _context), do: Ash.Query.load(query, @load)
end
