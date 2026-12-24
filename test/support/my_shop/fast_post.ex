# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.FastPost do
  @moduledoc "A courier with a price list of its own, which a real one asks its account for."

  use MishkaCommerce.Plugin.Carrier,
    key: "my_shop.fast_post",
    label: "Fast Post",
    summary: "Parcels in the whole country."

  alias MishkaCommerce.Amount

  @impl true
  def state(_site_id), do: :on

  @impl true
  def rates(%{country: "US", weight_grams: grams, currency: currency}) do
    kilos = ceil(grams / 1_000)

    {:ok,
     [
       offer("ground", "Fast Post Ground", "2 to 4 days", Amount.of(currency, 5 + kilos)),
       offer("air", "Fast Post Air", "1 day", Amount.of(currency, 15 + 3 * kilos))
     ]}
  end

  def rates(_elsewhere), do: {:ok, []}

  @impl true
  def label(%{reference: id, service: service, request: request}) do
    {:ok, offers} = rates(request)
    %{name: name, price: cost} = Enum.find(offers, &(&1.service == service))
    {:ok, %{ref: "label-" <> id, number: "FP" <> number(id), name: name, cost: cost}}
  end

  @impl true
  def paper(%{number: number}), do: {:ok, %{type: "application/pdf", body: "%PDF-1.4 " <> number}}

  @impl true
  def page(number), do: "https://fast-post.example/follow/" <> number

  @impl true
  def scans(%{number: number}) do
    {:ok,
     [
       %{
         key: number <> "-1",
         kind: :picked_up,
         at: ~U[2026-07-31 14:20:00Z],
         place: "Portland, OR"
       }
     ]}
  end

  defp number(id), do: id |> String.replace("-", "") |> String.slice(-12, 12) |> String.upcase()

  defp offer(service, name, takes, price),
    do: %{service: service, name: name, takes: takes, price: price}
end
