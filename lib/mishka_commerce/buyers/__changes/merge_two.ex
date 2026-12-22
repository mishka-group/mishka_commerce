# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Changes.MergeTwo do
  @moduledoc """
  Runs the merge a `MishkaCommerce.Buyers.MergeForm` was filled for, as the person who sent it. Both customers
  are read as that person, so a customer of another store is not there for them.
  """

  use Ash.Resource.ManualCreate

  @impl true
  def create(changeset, _opts, %{actor: actor, tenant: tenant}) do
    %{one_id: one, other_id: other, keep: keep, email_of: email, name_of: name} =
      changeset.attributes

    [stays, goes] = if keep == :one, do: [one, other], else: [other, one]
    opts = [actor: actor, tenant: tenant]
    chosen = %{email_of: whose(email), name_of: whose(name)}

    with {:ok, kept} <- MishkaCommerce.get_customer(stays, opts),
         {:ok, %{id: id}} <- MishkaCommerce.merge_customer(kept, goes, chosen, opts) do
      form =
        struct(
          changeset.resource,
          [id: Ash.UUID.generate()] ++ Enum.to_list(changeset.attributes)
        )

      {:ok, %{form | kept_id: id}}
    end
  end

  defp whose(:stays), do: :kept
  defp whose(:goes), do: :other
end
