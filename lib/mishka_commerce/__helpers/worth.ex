# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.Worth do
  @moduledoc """
  How much a unit of a currency is worth, by its power of ten alone, for a limit that catches a slip of the hand in every
  currency: 99,999 is a lot of dollars and a bus ticket in rial.

      Worth.scale("USD")   #=> 1
      Worth.scale("JPY")   #=> 100
      Worth.scale("IRR")   #=> 1_000_000

  It is no exchange rate, and no price is ever worked out with it.
  """

  @scales %{
    10 =>
      ~w(BWP CNY CZK DKK EGP ERN GTQ HKD HNL MAD MDL MOP MXN NOK SEK SZL THB TWD UAH UYU ZAR ZMW),
    100 =>
      ~w(AFN ALL AMD AOA BDT BTN CVE DOP DZD ETB GMD HTG HUF INR ISK JMD JPY KES KGS KMF KZT LKR LRD MKD MRU MUR MZN
         NIO NPR PHP PKR RSD RUB TRY VUV XPF YER),
    1_000 =>
      ~w(ARS BIF CDF CLP COP CRC DJF GYD IQD KRW MMK MNT MWK NGN RWF SDG SOS SSP SYP TZS UGX VES XAF XOF),
    10_000 => ~w(GNF IDR KHR LAK MGA PYG SLL UZS VND),
    100_000 => ~w(LBP),
    1_000_000 => ~w(IRR)
  }

  @doc "The power of ten nearest to how many units of the currency a dollar buys, 1 for the strong ones."
  @spec scale(String.t()) :: pos_integer()
  for {scale, currencies} <- @scales do
    def scale(currency) when currency in unquote(currencies), do: unquote(scale)
  end

  def scale(_strong), do: 1
end
