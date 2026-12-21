# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Changes.EventSite do
  @moduledoc """
  Writes an event's `site_id` as it is recorded in `MishkaCommerce.EventLog`: the tenant the action ran
  under, else the site its input or its metadata names. A master's action that bypasses the tenant ends
  with `TenantFromSite`, which gives it one.
  """

  use Ash.Resource.Change

  alias Ash.Changeset

  @impl true
  def change(changeset, _opts, _context) do
    site_id = changeset.tenant || Enum.find_value([:data, :metadata], &named(changeset, &1))
    Changeset.force_change_attribute(changeset, :site_id, site_id)
  end

  defp named(changeset, attribute) do
    case Changeset.get_attribute(changeset, attribute) do
      %{site_id: site_id} -> site_id
      %{"site_id" => site_id} -> site_id
      _none -> nil
    end
  end
end
