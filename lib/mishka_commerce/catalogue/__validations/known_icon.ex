# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Validations.KnownIcon do
  @moduledoc "The icon of a record is one that can be drawn (`MishkaCommerce.Catalogue.Looks.icon?/1`)."

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Catalogue.Looks

  @impl true
  def validate(changeset, _opts, _context) do
    if Looks.icon?(Ash.Changeset.get_attribute(changeset, :icon)),
      do: :ok,
      else: {:error, field: :icon, message: dgettext_noop("errors", "is not an icon of the list")}
  end

  @impl true
  def atomic(changeset, opts, context), do: validate(changeset, opts, context)
end
