# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.Points do
  @moduledoc "The loyalty points of the buyer, as a word in the text of an email."

  use MishkaCommerce.Plugin.EmailWord,
    key: "my_shop.points",
    label: "Loyalty points",
    summary: "How many points the buyer has.",
    word: "points",
    example: "120",
    emails: ["confirm"]

  @impl true
  def value(%{customer_id: nil}, _site_id), do: {:ok, "0"}
  def value(_known, _site_id), do: {:ok, MishkaCmsCore.Localized.number(1200)}
end
