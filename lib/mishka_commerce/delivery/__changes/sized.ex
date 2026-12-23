# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.Sized do
  @moduledoc "Reads the size of a box as it was written into three numbers for the couriers (`MishkaCommerce.Delivery.Size`), or refuses it."

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.Size

  @impl true
  def change(changeset, _opts, _context) do
    case Changeset.fetch_change(changeset, :size) do
      {:ok, "" <> _ = written} -> sized(changeset, Size.read(written))
      _not_changed_or_empty -> changeset
    end
  end

  defp sized(changeset, {:ok, sides}), do: Changeset.force_change_attributes(changeset, sides)

  defp sized(changeset, :error) do
    Changeset.add_error(changeset,
      field: :size,
      message:
        dgettext_noop("errors", "Write three sides and their unit, such as 20 × 15 × 10 cm.")
    )
  end
end
