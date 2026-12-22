# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.TaxTry do
  @moduledoc """
  "What a cart is charged" of the Tax page: a cart of one thing sent to a place the store collects in, worked out by the
  same `MishkaCommerce.Pay.Tax.calculate/3` a checkout asks. It asks the tax service, so a page runs it on a press and
  away from itself. Nothing of it is kept, and nothing is told to the service as a sale.

  In the United States a rate is that of an address and not of a state alone, so a state is asked for at its capital.
  """

  alias MishkaCommerce.Money
  alias MishkaCommerce.Pay.{Tax, TaxRegistration}

  @capitals %{
    "AL" => "36104",
    "AK" => "99801",
    "AZ" => "85007",
    "AR" => "72201",
    "CA" => "95814",
    "CO" => "80203",
    "CT" => "06103",
    "DC" => "20001",
    "DE" => "19901",
    "FL" => "32301",
    "GA" => "30303",
    "HI" => "96813",
    "IA" => "50309",
    "ID" => "83702",
    "IL" => "62701",
    "IN" => "46204",
    "KS" => "66603",
    "KY" => "40601",
    "LA" => "70802",
    "MA" => "02108",
    "MD" => "21401",
    "ME" => "04330",
    "MI" => "48933",
    "MN" => "55101",
    "MO" => "65101",
    "MS" => "39201",
    "MT" => "59601",
    "NC" => "27601",
    "ND" => "58501",
    "NE" => "68508",
    "NH" => "03301",
    "NJ" => "08608",
    "NM" => "87501",
    "NV" => "89701",
    "NY" => "12207",
    "OH" => "43215",
    "OK" => "73102",
    "OR" => "97301",
    "PA" => "17101",
    "RI" => "02903",
    "SC" => "29201",
    "SD" => "57501",
    "TN" => "37219",
    "TX" => "78701",
    "UT" => "84111",
    "VA" => "23219",
    "VT" => "05602",
    "WA" => "98501",
    "WI" => "53703",
    "WV" => "25301",
    "WY" => "82001"
  }

  @typedoc "What the cart came to."
  @type answer :: %{items: Money.t(), tax: Money.t(), total: Money.t(), inside?: boolean()}

  @doc "Whether a cart can be tried for `place`: a tax of the United States is asked for by postcode."
  @spec possible?(TaxRegistration.t()) :: boolean()
  def possible?(%{state: :collecting, country: "US", region: region}),
    do: is_map_key(@capitals, region)

  def possible?(%{state: state}), do: state == :collecting

  @doc "Whether the answer for `place` is that of its capital."
  @spec at_capital?(%{:country => String.t(), optional(atom()) => any()}) :: boolean()
  def at_capital?(%{country: country}), do: country == "US"

  @doc "Asks the tax service for a cart of `items` sent to `place`."
  @spec ask(String.t(), Money.t(), TaxRegistration.t()) :: {:ok, answer()} | {:error, String.t()}
  def ask(site_id, %Money{} = items, place) do
    asked = %{
      cart_id: "try-" <> place.id,
      currency: items.currency,
      address: address(place),
      lines: [%{reference: "one", amount: items, quantity: 1, tax_code: nil}],
      delivery: nil,
      no_tax: false
    }

    case Tax.calculate(site_id, asked) do
      {:ok, answer} -> {:ok, said(items, answer)}
      {:off, sentence} -> {:error, sentence}
      {:error, sentence} -> {:error, sentence}
    end
  end

  defp address(%{country: "US", region: region}),
    do: %{country: "US", state: region, postal_code: @capitals[region]}

  defp address(%{country: country, region: nil}), do: %{country: country}
  defp address(%{country: country, region: region}), do: %{country: country, state: region}

  defp said(%Money{minor: minor} = items, %{tax_minor: tax, in_prices: inside?}) do
    %{
      items: items,
      tax: %{items | minor: tax},
      total: %{items | minor: if(inside?, do: minor, else: minor + tax)},
      inside?: inside?
    }
  end
end
