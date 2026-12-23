# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.Wallet do
  @moduledoc "The phone wallet of the shop's bank, for orders of at most 500."

  use MishkaCommerce.Plugin.PayWay,
    key: "my_shop.wallet",
    label: "Phone wallet",
    summary: "Paid with the wallet of the phone, up to 500.",
    provider: "my_bank",
    method: "wallet",
    buyer_text: "You confirm it in the app of your bank."

  alias MishkaCommerce.Amount

  @most 500

  @impl true
  def fits?(%{total: total}, _site_id),
    do: Amount.compare(total, Amount.of(total.currency, @most)) != :gt
end
