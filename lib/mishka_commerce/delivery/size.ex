# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Size do
  @moduledoc """
  The size of a box as a person writes it, "20 × 15 × 10 cm", and as a courier counts it, three whole numbers of millimetres.

      Size.read("20 × 15 × 10 cm")
      #=> {:ok, %{length_mm: 200, width_mm: 150, height_mm: 100}}
      Size.read("8 x 6 x 4 in")
      #=> {:ok, %{length_mm: 203, width_mm: 152, height_mm: 102}}
      Size.read("shoe box")
      #=> :error

  The unit has to be there: millimetres, centimetres or inches. Commerce does not guess which one a bare number is in.
  """

  @number "([0-9]+(?:[.,][0-9]+)?)"
  @times "\\s*[x×*]\\s*"
  @shape Regex.compile!(
           "\\A\\s*#{@number}#{@times}#{@number}#{@times}#{@number}\\s*(mm|cm|in|inch|inches|\"|″)\\s*\\z",
           "iu"
         )
  @most 5_000

  @type t :: %{length_mm: pos_integer(), width_mm: pos_integer(), height_mm: pos_integer()}

  @doc "The three sides in millimetres, the longest one as it was written first or not. None is above five metres."
  @spec read(String.t()) :: {:ok, t()} | :error
  def read(text) do
    with [_all, length, width, height, unit] <- Regex.run(@shape, text),
         [_length, _width, _height] = sides <-
           for(side <- [length, width, height], mm = mm(side, unit), mm in 1..@most, do: mm) do
      named = Enum.zip([:length_mm, :width_mm, :height_mm], sides)
      {:ok, Map.new(named)}
    else
      _unread -> :error
    end
  end

  defp mm(side, unit) do
    side
    |> String.replace(",", ".")
    |> Decimal.new()
    |> Decimal.mult(factor(String.downcase(unit)))
    |> Decimal.round(0, :half_up)
    |> Decimal.to_integer()
  end

  defp factor("mm"), do: 1
  defp factor("cm"), do: 10
  defp factor(_inches), do: Decimal.new("25.4")
end
