# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.TaxNumber do
  @moduledoc """
  Whether a tax number has the shape its country gives them. It says nothing of whether the number is real:
  that is asked of a tax office, by a tax provider. The form asks for the shape; a number that came another way
  is shown with "Does not fit".
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  @shapes %{
    "US" => ~r/^\d{2}-?\d{7}$/,
    "CA" => ~r/^\d{9}(RT\d{4})?$/,
    "JP" => ~r/^T?\d{13}$/,
    "AE" => ~r/^\d{15}$/,
    "SA" => ~r/^3\d{14}$/,
    "NO" => ~r/^(NO)?\d{9}(MVA)?$/
  }
  @other ~r/^[A-Z]{2}[0-9A-Z]{6,12}$/

  @doc "Whether `number` has the shape of `country`. Blanks do not count."
  @spec fits?(String.t(), String.t()) :: boolean()
  def fits?(number, country),
    do: Regex.match?(Map.get(@shapes, country, @other), String.replace(number, ~r/\s/u, ""))

  @doc "What a number of `country` looks like."
  @spec hint(String.t() | nil) :: String.t()
  def hint("US"), do: gettext("An EIN has 9 digits, such as 12-3456789.")
  def hint("CA"), do: gettext("A business number has 9 digits, such as 123456789.")
  def hint("JP"), do: gettext("13 digits, such as T1234567890123.")
  def hint("AE"), do: gettext("15 digits, such as 100123456700003.")
  def hint("SA"), do: gettext("15 digits that start with 3, such as 300123456700003.")
  def hint("NO"), do: gettext("9 digits, such as 123456789MVA.")

  def hint(_other),
    do:
      gettext("Two letters of the country, then 6 to 12 digits or letters, such as DE123456789.")
end
