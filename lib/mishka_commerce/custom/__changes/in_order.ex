# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Changes.InOrder do
  @moduledoc """
  Moves a custom field to the place `to` among those of its record that a page lists, and gives every other the place it stands
  in. The fields of the store are held meanwhile, so two moves at once leave one order.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Custom.Fields

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.before_action(changeset, fn %{data: %{id: id, record: record, site_id: site_id}} =
                                            moving ->
      Fields.alone(site_id, fn ->
        others = record |> Fields.of(site_id) |> Enum.reject(&(&1.id == id))
        to = moving |> Changeset.get_argument(:to) |> min(length(others))
        {before, later} = Enum.split(others, to)
        place(before, 0)
        place(later, to + 1)
        Changeset.force_change_attribute(moving, :position, to)
      end)
    end)
  end

  defp place(fields, first) do
    for {field, at} <- Enum.with_index(fields, first), field.position != at do
      Ash.update!(field, %{position: at},
        action: :system_place,
        tenant: field.site_id,
        authorize?: false
      )
    end
  end
end
