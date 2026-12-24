# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Helpers.Held do
  @moduledoc """
  The `custom` of a row as the database has it now, with the row locked. A save goes over it, so two people who fill in two
  fields of one record at once both keep what they wrote, whatever their page had read before.
  """

  require Ash.Query

  @doc "The changeset with the `custom` its row has now. A new record has none."
  @spec now(Ash.Changeset.t()) :: Ash.Changeset.t()
  def now(%{action_type: :create, data: data} = changeset),
    do: %{changeset | data: %{data | custom: %{}}}

  def now(%{data: %{id: id, site_id: site_id} = data, resource: resource} = changeset) do
    %{custom: custom} =
      resource
      |> Ash.Query.filter(id == ^id)
      |> Ash.Query.select([:custom])
      |> Ash.Query.lock(:for_update)
      |> Ash.read_one!(tenant: site_id, authorize?: false, not_found_error?: true)

    %{changeset | data: %{data | custom: custom}}
  end
end
