# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Calculations.InOtherLetters do
  @moduledoc """
  Whether the email of a row has letters beside a to z. Only such a domain is written in two ways, and since
  `MishkaCommerce.Buyers.Helpers.email/1` it is kept in the other, so this finds the rows from before
  (`MishkaCommerce.Buyers.Spellings`).
  """

  use Ash.Resource.Calculation

  @impl true
  def expression(_opts, _context),
    do: expr(fragment("octet_length(?::text) > char_length(?::text)", email, email))
end
