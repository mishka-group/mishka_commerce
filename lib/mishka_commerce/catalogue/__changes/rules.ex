# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.Rules do
  @moduledoc """
  The rules of a collection. As it is made, one kept by hand has none and is in the order of a person, and one that fills
  itself is in an order of its own. Afterwards `way: :add` puts new ones in, at a place when the action gives one, and `way: :drop`
  takes one away: both on the row as it is by then.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Catalogue.CollectionFields
  alias MishkaCommerce.Catalogue.Helpers.Held
  alias MishkaCommerce.Conditions

  @impl true
  def change(changeset, [], _context) do
    case {Changeset.get_attribute(changeset, :kind), Changeset.get_attribute(changeset, :sort)} do
      {:hand, _sort} -> Changeset.force_change_attribute(changeset, :rules, [])
      {:rule, :by_hand} -> Changeset.force_change_attribute(changeset, :sort, :best)
      _sorted -> changeset
    end
  end

  def change(changeset, opts, _context) do
    Changeset.before_action(changeset, fn changeset ->
      changeset |> Held.of(:rule) |> written(opts[:way], opts[:most])
    end)
  end

  defp written(%{valid?: false} = changeset, _way, _most), do: changeset

  defp written(%{data: %{rules: rules, site_id: site_id}} = changeset, :add, most) do
    given = Changeset.get_argument(changeset, :rules)
    at = Changeset.get_argument(changeset, :at) || length(rules)

    case refusal(given, rules, most) || new_problem(given, site_id) do
      nil -> keep(changeset, rules |> List.insert_at(at, given) |> List.flatten())
      message -> Changeset.add_error(changeset, field: :rules, message: message)
    end
  end

  defp written(%{data: %{rules: rules}} = changeset, :drop, _most) do
    rule = Changeset.get_argument(changeset, :rule)

    case List.delete(rules, rule) do
      [] ->
        message =
          dgettext_noop(
            "errors",
            "An automatic collection needs one rule. Add another rule first, or delete the collection."
          )

        Changeset.add_error(changeset, field: :rules, message: message)

      left ->
        keep(changeset, left)
    end
  end

  defp refusal(given, rules, most) do
    cond do
      Enum.any?(given, &(&1 in rules)) ->
        dgettext_noop("errors", "The collection has this rule already.")

      length(given) + length(rules) > most ->
        dgettext_noop("errors", "A collection takes eight rules at most.")

      true ->
        nil
    end
  end

  defp new_problem(given, site_id), do: Conditions.problem(given, CollectionFields.all(site_id))

  defp keep(changeset, rules), do: Changeset.force_change_attribute(changeset, :rules, rules)
end
