# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Validations.CompareAt do
  @moduledoc "The price before is higher than the price, or there is none."

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset

  @impl true
  def validate(changeset, _opts, _context) do
    price = Changeset.get_attribute(changeset, :price_minor)

    case Changeset.get_attribute(changeset, :compare_at_minor) do
      before when is_integer(before) and (is_nil(price) or before <= price) ->
        {:error,
         field: :compare_at_minor,
         message: dgettext_noop("errors", "is to be higher than the price, or empty")}

      _none_or_higher ->
        :ok
    end
  end
end
