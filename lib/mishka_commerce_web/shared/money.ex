# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.Money do
  @moduledoc "One amount, or the lowest and the highest of many, in the reader's words."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Money

  @doc """
  The words of an amount or of `{from, to}`, and nothing for nothing:

      words({%Money{minor: 2800, currency: "USD"}, %Money{minor: 3200, currency: "USD"}})
      #=> "$28.00 to $32.00"
  """
  @spec words(Money.t() | {Money.t(), Money.t()} | nil) :: String.t() | nil
  def words(nil), do: nil
  def words(%Money{} = money), do: Money.format(money)

  def words({%Money{} = from, %Money{} = to}),
    do: gettext("{$from} to {$to}", from: Money.format(from), to: Money.format(to))
end
