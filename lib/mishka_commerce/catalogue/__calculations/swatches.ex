# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Calculations.Swatches do
  @moduledoc """
  What each value of an option looks like where a buyer picks one: `%{"Moss" => %{color: "#8f9f7c", ink: "#4a463c", photo: nil}}`.
  A value with nothing of its own is not in it, and is drawn as its word. The word stands beside a swatch as well.

  The pictures are read once for the whole list, one query a site, as the system.
  """

  use Ash.Resource.Calculation

  alias MishkaCommerce.Catalogue.{Look, Looks}

  @impl true
  def load(_query, _opts, _context), do: [:site_id, :looks]

  @impl true
  def calculate(options, _opts, _context) do
    paths =
      options
      |> Enum.group_by(& &1.site_id, & &1.looks)
      |> Enum.reduce(%{}, fn {site_id, looks}, paths ->
        Map.merge(paths, looks |> Enum.flat_map(&media/1) |> Looks.paths(site_id))
      end)

    Enum.map(options, &swatches(&1.looks, paths))
  end

  defp media(looks), do: for({_value, %{"media_id" => id}} <- looks, do: id)

  defp swatches(looks, paths) do
    for {value, %{color: color, photo: photo}} <- Looks.swatches(looks, paths),
        color || photo,
        into: %{},
        do: {value, %{color: color, ink: color && Look.ink(color), photo: photo}}
  end
end
