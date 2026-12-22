# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Calculations.Picture do
  @moduledoc """
  A photo's file as the core draws it: `%{relative_path:, dimensions:, placeholder:, dominant_color:}`,
  or nil when the site's library has it no more.

  The files are read once for the whole list, one query a site, as the system: who may see a photo is
  decided by the photo's own read, and the media row itself is never shown.
  """

  use Ash.Resource.Calculation

  require Ash.Query

  alias MishkaCmsCore.Runtime.Media

  @shown [:relative_path, :dimensions, :placeholder, :dominant_color]

  @impl true
  def load(_query, _opts, _context), do: [:site_id, :media_id]

  @impl true
  def calculate(photos, _opts, _context) do
    files =
      photos
      |> Enum.group_by(& &1.site_id, & &1.media_id)
      |> Enum.flat_map(&files/1)
      |> Map.new(&{&1.id, Map.take(&1, @shown)})

    Enum.map(photos, &Map.get(files, &1.media_id))
  end

  defp files({site_id, ids}) do
    Media
    |> Ash.Query.for_read(:read, %{}, tenant: site_id, authorize?: false)
    |> Ash.Query.filter(id in ^Enum.uniq(ids))
    |> Ash.Query.select([:id | @shown])
    |> Ash.read!(page: false)
  end
end
