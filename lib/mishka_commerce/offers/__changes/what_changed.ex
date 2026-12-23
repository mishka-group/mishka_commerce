# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Changes.WhatChanged do
  @moduledoc """
  Notes on a saved discount which rules this one save changed, for its Undo: `of/1` answers what they were, as the facts of
  a save that puts them back, and what they became. A rule somebody else changed is in neither.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias Ash.Resource.Info
  alias MishkaCommerce.Offers.Discount

  @noted :what_changed

  @type t :: %{was: map(), became: map()}

  @doc "What the save that answered this discount changed."
  @spec of(struct()) :: t()
  def of(discount),
    do: Ash.Resource.get_metadata(discount, @noted) || %{was: %{}, became: %{}}

  @impl true
  def change(changeset, _opts, _context) do
    changeset |> Changeset.before_action(&old_code/1) |> Changeset.after_action(&noted/2)
  end

  defp old_code(changeset) do
    case Changeset.get_argument(changeset, :new_code) do
      nil -> changeset
      _typed -> Changeset.put_context(changeset, @noted, code(changeset.data))
    end
  end

  defp code(discount),
    do: Ash.load!(discount, :code, authorize?: false, reuse_values?: false).code

  defp noted(%{data: before} = changeset, discount) do
    rules = Info.action(Discount, :update).accept
    changed = Enum.reject(rules, &(Map.get(before, &1) == Map.get(discount, &1)))
    noted = %{was: Map.take(before, changed), became: Map.take(discount, changed)}
    {:ok, Ash.Resource.put_metadata(discount, @noted, with_code(noted, changeset, discount))}
  end

  defp with_code(noted, %{context: %{@noted => was}}, discount) when is_binary(was) do
    %{
      was: Map.put(noted.was, :new_code, was),
      became: Map.put(noted.became, :code, code(discount))
    }
  end

  defp with_code(noted, _changeset, _discount), do: noted
end
