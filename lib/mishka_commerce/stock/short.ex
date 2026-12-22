# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Short do
  @moduledoc """
  There is not enough left of something. `variant_ids` are the ones that are short, for the code that asked.
  The sentence is for a buyer, so it says neither which number is left nor how many are missing.
  """

  use Splode.Error, fields: [variant_ids: []], class: :invalid
  use Gettext, backend: MishkaCmsCore.Gettext

  @impl true
  def message(%{variant_ids: variant_ids}) do
    dgettext(
      "errors",
      ".input {$count :number}\n.match $count\n1 {{There is not enough of it left.}}\n* {{There is not enough of some of them left.}}",
      count: max(length(variant_ids), 1)
    )
  end
end
