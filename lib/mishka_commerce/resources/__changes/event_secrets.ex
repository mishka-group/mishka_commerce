# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Changes.EventSecrets do
  @moduledoc """
  Leaves every attribute its resource calls `sensitive? true` out of an event as it is recorded in
  `MishkaCommerce.EventLog`. AshEvents does so for what was sent to the action (`data`), but not for what the
  action set by itself (`changed_attributes`), such as a new key a store asked for.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias Ash.Resource.Info

  @impl true
  def change(changeset, _opts, _context) do
    case Changeset.get_attribute(changeset, :resource) do
      nil -> changeset
      resource -> Enum.reduce([:data, :changed_attributes], changeset, &without(&2, &1, resource))
    end
  end

  defp without(changeset, column, resource) do
    kept =
      for {name, value} <- Changeset.get_attribute(changeset, column) || %{},
          into: %{},
          do: {name, if(!sensitive?(resource, name), do: value)}

    Changeset.force_change_attribute(changeset, column, kept)
  end

  defp sensitive?(resource, name) when is_atom(name),
    do: match?(%{sensitive?: true}, Info.attribute(resource, name))

  defp sensitive?(resource, name),
    do: Enum.any?(Info.attributes(resource), &(&1.sensitive? and to_string(&1.name) == name))
end
