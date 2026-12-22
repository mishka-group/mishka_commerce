# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Helpers.Options do
  @moduledoc "The words of a variant: its value of each option, in the order of the product's options."

  @doc """
  The values on one line, or nothing for a variant with none:

      label(%{"Size" => "250 ml", "Glaze" => "Oat"}, [%{name: "Glaze", position: 0}, %{name: "Size", position: 1}])
      #=> "Oat / 250 ml"
  """
  @spec label(map(), [map()]) :: String.t() | nil
  def label(values, options) do
    named = for %{name: name} <- Enum.sort_by(options, & &1.position), do: values[name]

    case Enum.reject(named, &is_nil/1) do
      [] -> nil
      words -> Enum.join(words, " / ")
    end
  end
end
