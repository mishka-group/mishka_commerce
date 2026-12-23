# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.KitSource do
  @moduledoc """
  Makes the kit bundle of the shop out of its sources, one folder a block in `priv/kit_src/`:

    * `component.json`: its name, what it is for, its attributes (`name`, `type`, `default`, `doc`, `values`), slots and helpers.
      `"visitor": true` gives it the four attributes every block that asks the shop has;
    * `template.heex`: what it draws.

  `MishkaCommerce.Storefront.BlockSource` makes each into a component of the CMS.
  """

  alias MishkaCommerce.Storefront.BlockSource

  @version "0.1.0"

  @doc "The bundle of the sources in `folder`, as JSON."
  @spec bundle(Path.t()) :: String.t()
  def bundle(folder) do
    components =
      for file <- folder |> Path.join("*/component.json") |> Path.wildcard() |> Enum.sort(),
          do: component(file)

    %{
      "$schema" => "mishka.ui_kit.bundle.v3",
      "name" => "mishka_commerce",
      "version" => @version,
      "components" => components,
      "icons" => [],
      "js_hooks" => [],
      "stylesheets" => []
    }
    |> ordered()
    |> Jason.encode!(pretty: true)
    |> Kernel.<>("\n")
  end

  defp component(file) do
    template = file |> Path.dirname() |> Path.join("template.heex") |> File.read!()

    file
    |> File.read!()
    |> Jason.decode!()
    |> Map.put("template", String.trim_trailing(template))
    |> BlockSource.component("mishka_commerce")
  end

  # The same sources make the same file, so a diff of the bundle is a diff of the blocks.
  defp ordered(%{} = map) do
    map
    |> Enum.sort_by(fn {key, _value} -> {key == "template", key} end)
    |> Enum.map(fn {key, value} -> {key, ordered(value)} end)
    |> Jason.OrderedObject.new()
  end

  defp ordered(list) when is_list(list), do: Enum.map(list, &ordered/1)
  defp ordered(value), do: value
end
