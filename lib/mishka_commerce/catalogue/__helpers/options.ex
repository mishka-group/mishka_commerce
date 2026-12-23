# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Helpers.Options do
  @moduledoc "The words of a variant: its value of each option, in the order of the product's options."

  @doc """
  The values on one line, or nothing for a variant with none:

      label(%{"Size" => "250 ml", "Glaze" => "Oat"}, [%{name: "Glaze", position: 0}, %{name: "Size", position: 1}])
      #=> "Oat / 250 ml"

  An option with `words` says those in the place of its values: `%{name: "Glaze", position: 0, words: %{"Oat" => "Avena"}}`.
  """
  @spec label(map(), [map()]) :: String.t() | nil
  def label(values, options) do
    named =
      for %{name: name} = option <- Enum.sort_by(options, & &1.position),
          value = values[name],
          do: get_in(option, [Access.key(:words, %{}), value]) || value

    case named do
      [] -> nil
      words -> Enum.join(words, " / ")
    end
  end
end
