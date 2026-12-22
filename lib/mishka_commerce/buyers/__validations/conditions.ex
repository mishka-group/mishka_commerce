# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Validations.Conditions do
  @moduledoc """
  One to three conditions, each of a field the store has (`MishkaCommerce.Buyers.SegmentFields`). A segment with none would be
  every buyer by mistake.
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Buyers.SegmentFields

  @impl true
  def validate(%{tenant: site_id} = changeset, _opts, _context) do
    case Changeset.get_attribute(changeset, :conditions) do
      [_one] = conditions -> said(conditions, site_id)
      [_one, _two] = conditions -> said(conditions, site_id)
      [_one, _two, _three] = conditions -> said(conditions, site_id)
      _none_or_too_many -> wrong(dgettext_noop("errors", "needs one to three conditions"))
    end
  end

  defp said(conditions, site_id) do
    case SegmentFields.problem(conditions, site_id) do
      nil -> :ok
      sentence -> wrong(sentence)
    end
  end

  defp wrong(sentence), do: {:error, field: :conditions, message: sentence}
end
