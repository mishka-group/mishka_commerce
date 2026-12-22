# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Validations.KnownCurrency do
  @moduledoc "Refuses a currency nobody pays with today (`MishkaCommerce.Helpers.Currencies`)."

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerce.Helpers.Currencies

  @impl true
  def validate(changeset, _opts, _context) do
    case changeset |> Ash.Changeset.get_attribute(:currency) |> Currencies.known?() do
      true ->
        :ok

      false ->
        {:error,
         InvalidAttribute.exception(
           field: :currency,
           message: dgettext_noop("errors", "This is no currency we know.")
         )}
    end
  end
end
