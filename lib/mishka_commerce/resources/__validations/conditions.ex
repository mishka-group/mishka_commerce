# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Validations.Conditions do
  @moduledoc """
  One to `most:` conditions in the attribute `on:`, each of a field the store has (`fields:`, a `MishkaCommerce.Conditions`).
  None at all would be everything by mistake.

      validate {Conditions, on: :conditions, most: 3, fields: SegmentFields, else: "needs one to three conditions"}

  Only what is new is looked at: a condition that was right when it was saved stays, whatever became of its plugin.
  """

  use Ash.Resource.Validation

  alias Ash.Changeset
  alias MishkaCommerce.Conditions

  @impl true
  def validate(%{data: data, tenant: site_id} = changeset, opts, _context) do
    [on: on, most: most, fields: fields, else: message] = opts
    held = Map.get(data, on) || []

    case Changeset.get_attribute(changeset, on) || [] do
      [_one | _more] = given when length(given) <= most ->
        said(on, Conditions.problem(given -- held, fields.all(site_id)))

      _none_or_too_many ->
        {:error, field: on, message: message}
    end
  end

  defp said(_on, nil), do: :ok
  defp said(on, sentence), do: {:error, field: on, message: sentence}
end
