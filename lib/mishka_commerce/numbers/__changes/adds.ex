# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.Changes.Adds do
  @moduledoc """
  Adds what is given to the row that is there, in the database, so of two orders at one moment none is lost. What is not given
  adds nothing.
  """

  use Ash.Resource.Change

  import Ash.Expr

  alias Ash.Changeset
  alias Ash.Resource.Info
  alias MishkaCommerce.Amount

  @impl true
  def change(%{resource: resource} = changeset, _opts, _context) do
    currency = Changeset.get_attribute(changeset, :currency)
    fields = resource.adds()

    changeset =
      Enum.reduce(fields, changeset, fn field, changeset ->
        if is_nil(Changeset.get_attribute(changeset, field)),
          do:
            Changeset.force_change_attribute(changeset, field, nothing(resource, field, currency)),
          else: changeset
      end)

    Changeset.atomic_update(changeset, Map.new(fields, &{&1, more(resource, &1)}))
  end

  defp nothing(resource, field, currency),
    do: if(amount?(resource, field), do: Amount.of(currency, 0), else: 0)

  defp more(resource, field) do
    if amount?(resource, field),
      do: expr(^ref(field) + type(upsert_conflict(^field), ^Amount)),
      else: expr(^ref(field) + upsert_conflict(^field))
  end

  defp amount?(resource, field), do: Info.attribute(resource, field).type == Amount
end
