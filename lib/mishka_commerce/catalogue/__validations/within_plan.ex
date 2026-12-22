# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Validations.WithinPlan do
  @moduledoc "Whether the store may have one more product (`MishkaCommerce.Limits`)."

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Limits

  @meters [:product]

  @impl true
  def validate(changeset, _opts, _context) do
    site_id = changeset.tenant || Ash.Changeset.get_attribute(changeset, :site_id)

    case Enum.all?(@meters, &Limits.allowed?(site_id, &1)) do
      true ->
        :ok

      false ->
        {:error,
         field: :status, message: dgettext_noop("errors", "the store's plan has no room for more")}
    end
  end
end
