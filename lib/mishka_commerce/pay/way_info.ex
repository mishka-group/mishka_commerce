# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.WayInfo do
  @moduledoc """
  A way to pay as a page shows it: the store's row (`MishkaCommerce.Pay.Way`) with the words of its plugin
  (`MishkaCommerce.Plugin.PayWay`) and what the store's connection says.
  """

  use GuardedStruct

  alias MishkaCommerce.Plugin.PayWay
  alias MishkaPay.Provider

  guardedstruct do
    field :key, String.t(), enforce: true, doc: "What names it at the checkout: `stripe:card`."
    field :provider, String.t(), enforce: true
    field :method, String.t()
    field :label, String.t(), enforce: true
    field :summary, String.t()
    field :icon, String.t(), default: "hero-credit-card"
    field :by_hand, boolean(), default: false, doc: "Whether a person of the store marks it paid."
    field :key_set, atom(), doc: "The set of keys its next checkout uses."
    field :buyer_text, String.t(), doc: "What the buyer is told."
  end

  @doc "The way of `row`, or nil when its plugin is off or gone."
  @spec of(struct(), struct() | nil) :: t() | nil
  def of(row, connection) do
    case PayWay.of(row.provider, row.site_id) do
      [] when row.method == nil -> build(row, connection, own_page(row.provider))
      ways -> build(row, connection, Enum.find(ways, &(&1.method == row.method)))
    end
  end

  defp own_page(provider) do
    %{
      label: Provider.label_of(provider),
      summary: nil,
      icon: "hero-credit-card",
      by_hand: false,
      buyer_text: nil
    }
  end

  defp build(_row, _connection, nil), do: nil

  defp build(row, connection, way) do
    said = Map.take(way, [:label, :summary, :icon, :by_hand])

    {:ok, info} =
      said
      |> Map.merge(%{
        key: key(row),
        provider: row.provider,
        method: row.method,
        key_set: connection && connection.mode,
        buyer_text: (connection && connection.buyer_text) || way.buyer_text
      })
      |> builder()

    info
  end

  @doc "The name of a row at the checkout."
  @spec key(%{provider: String.t(), method: String.t() | nil}) :: String.t()
  def key(%{provider: provider, method: nil}), do: provider
  def key(%{provider: provider, method: method}), do: "#{provider}:#{method}"
end
