# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.Version do
  @moduledoc """
  The optimistic lock of a row people edit: the write goes through only while the row still has the
  `version` it was read with, and counts it up. Else it is refused as `Ash.Error.Changes.StaleRecord`.

  Ash's own `optimistic_lock/1` does the same, but may count up in the database, which AshEvents refuses
  for a row it writes down. `MishkaCommerce.Resources.Fragments.EditedByPeople` puts Ash's on the saves of a
  form; a product is guarded on each of its actions, its deletion too.
  """

  use Ash.Resource.Change

  alias Ash.Changeset

  @impl true
  def change(%{action_type: :destroy} = changeset, _opts, _context), do: held(changeset)

  def change(%{data: %{version: version}} = changeset, _opts, _context) do
    changeset
    |> held()
    |> Changeset.force_change_attribute(:version, version + 1)
  end

  defp held(%{data: %{version: version}} = changeset),
    do: Changeset.filter(changeset, version: [eq: version])
end
