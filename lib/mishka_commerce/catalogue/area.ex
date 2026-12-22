# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Area do
  @moduledoc """
  The catalogue area: products with their texts, options, variants, photos and sets, and collections. Its
  data and rules are here; its pages come with their own lanes.
  """

  @behaviour MishkaCommerce.Area

  @impl true
  def plugins, do: [MishkaCommerce.Catalogue.Hooks.ProductTexts]

  @impl true
  def samples, do: [MishkaCommerce.Catalogue.Samples]
end
