# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Validations.KnownKind do
  @moduledoc """
  A product's kind is `physical` or one a plugin of the store gives (`MishkaCommerce.Catalogue.Kinds`).
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Catalogue.Kinds

  @impl true
  def validate(changeset, _opts, _context) do
    site_id = changeset.tenant || Changeset.get_attribute(changeset, :site_id)

    case Kinds.known?(Changeset.get_attribute(changeset, :kind), site_id) do
      true ->
        :ok

      false ->
        {:error, field: :kind, message: dgettext_noop("errors", "is not a kind of this store")}
    end
  end
end
