# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Checks.FromProduct do
  @moduledoc """
  Whether a write of a product's part (a text, an option, a variant, a photo) comes from the product
  itself, which is the only way in: the rules that look at the parts together, such as the most variants
  a product has, are kept there (`MishkaCommerce.Catalogue.Changes.SaveContent`).
  """

  use Ash.Policy.SimpleCheck

  alias MishkaCommerce.Catalogue.Product

  @impl true
  def describe(_opts), do: "written by its product"

  @impl true
  def match?(_actor, %{changeset: %{context: %{accessing_from: %{source: Product}}}}, _opts),
    do: true

  def match?(_actor, _context, _opts), do: false
end
