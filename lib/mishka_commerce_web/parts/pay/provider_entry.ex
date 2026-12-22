# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Pay.ProviderEntry do
  @moduledoc "What the card of a payment provider says (`MishkaCommerce.Pay.ProviderRow` in `ProviderCard`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Money
  alias MishkaCommerce.Pay.Keys
  alias MishkaCommerce.Plugin.PayWay
  alias MishkaCommerceWeb.Parts.Pay.Words

  @doc "The card of `row`."
  @spec entry(map(), map()) :: map()
  def entry(row, _state) do
    %{
      name: row.name,
      icon: icon(row),
      tone: if(row.by_hand, do: :ok, else: :info),
      state: row.state,
      sub: ways(row.id, row.site_id),
      facts: facts(row),
      account: account(row),
      alert: if(row.unfinished, do: gettext("Not finished: open it to see what is missing.")),
      ready?: row.state in [:connected, :test]
    }
  end

  @doc "The icon of a provider."
  @spec icon(map()) :: String.t()
  def icon(%{by_hand: true}), do: "bank"
  def icon(_by_a_provider), do: "card"

  @doc "The ways to pay a provider brings, in one line."
  @spec ways(String.t(), String.t()) :: String.t()
  def ways(provider, site_id) do
    case PayWay.of(provider, site_id) do
      [] -> gettext("Its own page, with the ways it offers there")
      ways -> Enum.map_join(ways, ", ", & &1.label)
    end
  end

  defp facts(%{sums: sums} = row) do
    [
      {gettext("Of the money"), of_the_money(row)},
      {gettext("Fees"), fees(row)},
      {gettext("Go through"), Words.percent(sums.rate)}
    ]
  end

  @doc "The part of the store's money that came through a provider, in the past tense once it is disconnected."
  @spec of_the_money(map()) :: String.t()
  def of_the_money(%{state: :broken, share: share}) when is_float(share),
    do: gettext("was {$part}", part: Words.percent(share))

  def of_the_money(%{share: share}), do: Words.percent(share)

  defp fees(%{by_hand: true}), do: gettext("None")
  defp fees(%{sums: %{fees: fees}}), do: Money.format(fees)

  defp account(%{state: :not_connected}), do: gettext("not connected for this store")
  defp account(%{state: :broken}), do: gettext("takes no new payments")

  defp account(%{id: id, connected_at: at}) do
    if Keys.needed?(id),
      do: gettext("connected {$ago}", ago: Localized.ago(at)),
      else: gettext("no account needed")
  end
end
