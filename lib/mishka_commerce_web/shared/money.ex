# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.Money do
  @moduledoc "One amount, or the lowest and the highest of many, in the reader's words."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Amount

  @doc """
  The words of an amount or of `{from, to}`, and nothing for nothing:

      words({Money.new(:USD, 28), Money.new(:USD, 32)})
      #=> "$28.00 to $32.00"
  """
  @spec words(Money.t() | {Money.t(), Money.t()} | nil) :: String.t() | nil
  def words(nil), do: nil
  def words(%Money{} = money), do: Amount.words(money)

  def words({%Money{} = from, %Money{} = to}),
    do: gettext("{$from} to {$to}", from: Amount.words(from), to: Amount.words(to))
end
