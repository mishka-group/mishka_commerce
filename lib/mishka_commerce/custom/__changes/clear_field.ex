# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Changes.ClearField do
  @moduledoc """
  Takes the values of an erased field out of the records that have one, five hundred at a time and each time in a transaction of
  its own, so no save of the store waits for all of them. The field goes last. A job that is stopped halfway goes on where it was
  (`MishkaCommerce.Custom.Field`, `:system_clear`).
  """

  use Ash.Resource.Change

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Custom.{Carriers, FieldValue}

  @at_once 500

  @impl true
  def change(changeset, _opts, _context) do
    changeset
    |> Changeset.before_transaction(&emptied/1)
    |> Changeset.after_transaction(&gone/2)
  end

  defp emptied(%{data: %{id: id, key: key, record: record, site_id: site_id}} = changeset) do
    ids =
      FieldValue
      |> Ash.Query.filter(field_id == ^id)
      |> Ash.Query.select([:record_id])
      |> Ash.Query.limit(@at_once)
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> Enum.map(& &1.record_id)

    if ids == [] do
      changeset
    else
      :ok = Carriers.forget(record, ids, key, site_id)
      emptied(changeset)
    end
  end

  defp gone(_changeset, {:ok, field}) do
    with :ok <-
           Ash.destroy(field, action: :system_remove, tenant: field.site_id, authorize?: false),
         do: {:ok, field}
  end

  defp gone(_changeset, error), do: error
end
