# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Changes.MoveWay do
  @moduledoc """
  Moves a way to pay past its neighbour (`to: :up | :down`), or to the place its argument `to` says
  (`to: :place`, counted from 0, and the last one when it is past the end). The store's ways are read again and locked in the
  transaction of the save, and counted from 0, so two moves at once leave one order with no gap. At the end of
  the list it is refused with a sentence.
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Resources.Helpers.EventLock

  @impl true
  def change(changeset, opts, _context),
    do: Changeset.before_action(changeset, &move(&1, opts[:to]))

  defp move(%{data: %{id: id, site_id: site_id}, resource: resource} = changeset, to) do
    :ok = EventLock.wait(resource, site_id)
    scope = [tenant: site_id, authorize?: false]

    ways =
      resource |> Ash.Query.for_read(:in_order) |> Ash.Query.lock(:for_update) |> Ash.read!(scope)

    from = Enum.find_index(ways, &(&1.id == id))

    case {to, from} do
      {:up, 0} -> refused(changeset, dgettext("errors", "It is the first way to pay already."))
      {:down, at} when at == length(ways) - 1 -> refused(changeset, last())
      {:place, at} -> placed(changeset, ways, at, place(changeset, ways), scope)
      {:up, at} -> placed(changeset, ways, at, at - 1, scope)
      {:down, at} -> placed(changeset, ways, at, at + 1, scope)
    end
  end

  defp place(changeset, ways),
    do: min(Changeset.get_argument(changeset, :to), length(ways) - 1)

  defp placed(changeset, ways, from, to, scope) do
    ways
    |> Enum.slide(from, to)
    |> Enum.with_index()
    |> Enum.each(fn {way, place} ->
      if way.id != changeset.data.id and way.position != place,
        do: Ash.update!(way, %{position: place}, [action: :system_place] ++ scope)
    end)

    Changeset.force_change_attribute(%{changeset | data: Enum.at(ways, from)}, :position, to)
  end

  defp last, do: dgettext("errors", "It is the last way to pay already.")

  defp refused(changeset, message),
    do: Changeset.add_error(changeset, field: :position, message: message)
end
