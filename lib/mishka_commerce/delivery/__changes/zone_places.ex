# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.ZonePlaces do
  @moduledoc """
  Saves the countries of a zone with the zone (`MishkaCommerce.Delivery.Places`): `way:` is `:new`, `:take_in`,
  `:let_out`, `:remove` or `:restore`.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.Places

  @impl true
  def change(changeset, [way: :new], _context) do
    Changeset.after_action(changeset, fn changeset, zone ->
      with :ok <- Places.put(zone, Changeset.get_argument(changeset, :countries)), do: {:ok, zone}
    end)
  end

  def change(changeset, [way: way], _context) do
    Changeset.before_action(changeset, fn %{data: zone} = changeset ->
      case save(way, zone, changeset) do
        :ok -> changeset
        {:error, error} -> Changeset.add_error(changeset, error)
      end
    end)
  end

  defp save(:take_in, zone, changeset),
    do: Places.take_in(zone, Changeset.get_argument(changeset, :country))

  defp save(:let_out, zone, changeset),
    do: Places.let_out(zone, Changeset.get_argument(changeset, :country))

  defp save(:remove, zone, _changeset), do: Places.live(zone, false)
  defp save(:restore, zone, _changeset), do: Places.live(zone, true)
end
