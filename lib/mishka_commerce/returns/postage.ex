# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Postage do
  @moduledoc "What the way back costs the buyer, by the rules of the store. A person may write another amount on the return."

  alias MishkaCommerce.{Amount, Settings}
  alias MishkaCommerce.Returns.Rules

  @doc "The postage that is taken off what the buyer gets, or nil when the store pays it or nothing is sent."
  @spec back(struct() | nil, boolean(), atom() | String.t(), String.t()) :: Money.t() | nil
  def back(%{labelled: true}, false, currency, site_id) do
    if Rules.on?(:buyer_pays, site_id) do
      back = Amount.of(currency, Settings.get(Rules.key(:cost), site_id))
      if Money.positive?(back), do: back
    end
  end

  def back(_way, _faulty, _currency, _site_id), do: nil
end
