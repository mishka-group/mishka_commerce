# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Changes.EventSecrets do
  @moduledoc """
  Leaves every attribute its resource, and every argument its action, calls `sensitive? true` out of an event as it is recorded in
  `MishkaCommerce.EventLog`. AshEvents does so for what was sent to the action (`data`), but not for what the
  action set by itself (`changed_attributes`), such as a new key a store asked for, nor for an argument, such as a
  discount's code.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias Ash.Resource.Info

  @impl true
  def change(changeset, _opts, _context) do
    case Changeset.get_attribute(changeset, :resource) do
      nil ->
        changeset

      resource ->
        secret = secret(resource, Changeset.get_attribute(changeset, :action))
        Enum.reduce([:data, :changed_attributes], changeset, &without(&2, &1, secret))
    end
  end

  # An event's keys are atoms as it is made and texts once it was kept.
  defp secret(resource, action) do
    arguments =
      case action && Info.action(resource, action) do
        %{arguments: arguments} -> arguments
        _none -> []
      end

    for %{sensitive?: true, name: name} <- Info.attributes(resource) ++ arguments,
        into: MapSet.new(),
        do: to_string(name)
  end

  defp without(changeset, column, secret) do
    kept =
      for {name, value} <- Changeset.get_attribute(changeset, column) || %{},
          into: %{},
          do: {name, if(to_string(name) not in secret, do: value)}

    Changeset.force_change_attribute(changeset, column, kept)
  end
end
