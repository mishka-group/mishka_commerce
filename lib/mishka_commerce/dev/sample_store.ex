# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Dev.SampleStore do
  @moduledoc """
  What one store of the sample world is: its folder's `store.json`
  (`MishkaCommerce.Dev.Samples`). `site` is the name of the development site it is opened on.
  """

  use GuardedStruct

  alias MishkaCommerce.Amount

  @facts [
    :currency,
    :time_zone,
    :home_country,
    :weight_unit,
    :legal_name,
    :address,
    :phone,
    :order_prefix,
    :plan,
    :goal
  ]

  guardedstruct enforce: true do
    field :key, String.t(), derives: "validate(string, not_empty)"
    field :site, String.t(), derives: "validate(string, not_empty)"
    field :name, String.t(), derives: "validate(string, not_empty)"
    field :sells, String.t(), derives: "validate(string, not_empty)"
    field :currency, String.t(), validator: {MishkaCommerce.Helpers.Currencies, :code}

    field :languages, list(String.t()),
      derives: "validate(list, not_empty)",
      doc: "The languages it sells in, its own first."

    field :time_zone, String.t(), derives: "validate(string, not_empty)"
    field :home_country, String.t(), derives: "validate(string, max_len=2, min_len=2)"
    field :weight_unit, String.t(), derives: "validate(enum=String[metric::imperial])"
    field :legal_name, String.t(), derives: "validate(string, not_empty)"
    field :address, String.t(), derives: "validate(string, not_empty)"
    field :phone, String.t(), derives: "validate(string, not_empty)"
    field :order_prefix, String.t(), derives: "validate(string, not_empty)"

    field :tax_in_prices, boolean(),
      derives: "validate(boolean)",
      doc: "Whether its prices hold the tax."

    field :plan, String.t(), derives: "validate(string, not_empty)"

    field :goal, String.t(),
      derives: "validate(string, not_empty)",
      doc: "What it wants to sell in a month, as `52000`."
  end

  @doc "What of it the store's profile holds (`MishkaCommerce.Store.StoreProfile`, `:system_set_up`)."
  @spec facts(t()) :: map()
  def facts(%__MODULE__{currency: currency, goal: goal} = store),
    do: store |> Map.take(@facts) |> Map.put(:goal, Amount.of(currency, goal))
end
