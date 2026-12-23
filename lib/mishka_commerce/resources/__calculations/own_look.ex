# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Calculations.OwnLook do
  @moduledoc """
  The `look` of a record with a colour and an icon of its own (`MishkaCommerce.Resources.Fragments.OwnTile`), as a
  `MishkaCommerce.Catalogue.Look`.

    * `usual:` - the icon while nobody chose one;
    * `offered:` - the icons its form offers first;
    * `picture:` - the setting of the CMS whose picture stands for it while nobody chose a colour or an icon, such as the
      site's logo for a store.
  """

  use Ash.Resource.Calculation

  alias MishkaCmsCore.Settings
  alias MishkaCommerce.Catalogue.{Look, Looks}

  @impl true
  def load(_query, _opts, _context), do: [:id, :site_id, :icon, :color]

  @impl true
  def calculate(records, opts, _context) do
    palettes =
      records |> Enum.map(& &1.site_id) |> Enum.uniq() |> Map.new(&{&1, Looks.palette(&1)})

    Enum.map(records, &look(&1, palettes[&1.site_id], opts))
  end

  defp look(%{id: id, site_id: site_id, color: color, icon: icon}, palette, opts) do
    Look.of(%{
      color: color,
      icon: icon,
      untouched: Looks.untouched(id, palette),
      usual: opts[:usual],
      main: if(is_nil(color) and is_nil(icon), do: picture(opts[:picture], site_id)),
      shared: nil,
      photos: %{},
      options: []
    })
  end

  defp picture(nil, _site_id), do: nil

  defp picture(setting, site_id) do
    case Settings.get(setting, nil, site_id) do
      "" <> address when address != "" -> address
      _none -> nil
    end
  end

  @doc "The options of the `look` of `resource`, or nothing when it has none of its own."
  @spec opts(module()) :: keyword() | nil
  def opts(resource) do
    case Ash.Resource.Info.calculation(resource, :look) do
      %{calculation: {__MODULE__, opts}} -> opts
      _product_or_none -> nil
    end
  end
end
