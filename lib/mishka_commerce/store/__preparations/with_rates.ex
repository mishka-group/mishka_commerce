# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Preparations.WithRates do
  @moduledoc """
  Puts on each currency of a store's list, as the metadata `:shown`, what its line says: `base`, the rate that
  is used (`MishkaCommerce.Store.Helpers.Rates.used/4`) and an example price in both, or `nil` while it has none.
  The profile and the plugins are asked once for the whole list.
  """

  use Ash.Resource.Preparation

  alias Ash.Resource
  alias MishkaCommerce.Store.Helpers.Rates

  @impl true
  def prepare(query, _opts, _context) do
    Ash.Query.after_action(query, fn %{tenant: site_id}, currencies ->
      {:ok, with_rates(currencies, site_id)}
    end)
  end

  defp with_rates([], _site_id), do: []

  defp with_rates(currencies, site_id) do
    %{currency: base} = MishkaCommerce.public_store_profile!(tenant: site_id)
    given = Rates.given(base, site_id)
    neat? = Rates.neat?(site_id)

    Enum.map(currencies, fn currency ->
      used = Rates.used(currency, base, given, site_id)

      Resource.put_metadata(currency, :shown, %{
        base: base,
        used: used,
        price: price(used, currency, base, neat?)
      })
    end)
  end

  defp price(nil, _currency, _base, _neat?), do: nil

  defp price(%{rate: rate}, %{code: code}, base, neat?) do
    rates = %Rates{base: base, neat?: neat?, rates: %{code => rate}}

    case Rates.show(rates, Rates.example(base), code) do
      {:ok, price} -> price
      :error -> nil
    end
  end
end
