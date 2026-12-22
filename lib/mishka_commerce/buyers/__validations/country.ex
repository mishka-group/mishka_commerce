# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Validations.Country do
  @moduledoc "Whether an attribute is the code of a country there is."

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FieldTypes.Countries

  @impl true
  def init(opts) do
    case is_atom(opts[:attribute]) do
      true -> {:ok, opts}
      false -> {:error, "Country needs the :attribute it is about"}
    end
  end

  @impl true
  def validate(changeset, opts, _context) do
    case Ash.Changeset.get_attribute(changeset, opts[:attribute]) in [nil | Countries.codes()] do
      true ->
        :ok

      false ->
        {:error, field: opts[:attribute], message: dgettext_noop("errors", "is not a country")}
    end
  end
end
