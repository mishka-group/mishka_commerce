# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.OfItsKind do
  @moduledoc """
  Keeps of a rate what its kind uses (`MishkaCommerce.Delivery.Kinds`): a rate that was "by what the cart comes to" and is one
  price now has no steps left, and what a plugin's kind asks for is kept as its own struct made it.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.Kinds

  @impl true
  def change(changeset, _opts, _context),
    do: changeset |> Changeset.get_attribute(:kind) |> kept(changeset)

  defp kept(nil, changeset), do: changeset
  defp kept("standard", changeset), do: put(changeset, steps: [], data: %{})

  defp kept("by_total", changeset),
    do: put(changeset, [data: %{}] ++ nothing(changeset, [:per_kg]))

  defp kept(kind, changeset) do
    case Kinds.cast(kind, Changeset.get_attribute(changeset, :data), changeset.tenant) do
      {:ok, data} ->
        amounts = nothing(changeset, [:price, :per_kg, :free_from])
        put(changeset, [steps: [], data: data] ++ amounts)

      {:error, message} ->
        Changeset.add_error(changeset, field: :data, message: message)
    end
  end

  defp nothing(changeset, names) do
    case Changeset.get_attribute(changeset, :currency) do
      nil -> []
      currency -> Enum.map(names, &{&1, Money.zero(currency)})
    end
  end

  defp put(changeset, values), do: Changeset.force_change_attributes(changeset, values)
end
