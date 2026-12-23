# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Validations.CompareAt do
  @moduledoc "The price before is higher than the price, or there is none."

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Amount

  @impl true
  def validate(changeset, _opts, _context) do
    price = Changeset.get_attribute(changeset, :price)
    before = Changeset.get_attribute(changeset, :compare_at)

    if is_nil(before) or higher?(before, price),
      do: :ok,
      else:
        {:error,
         field: :compare_at,
         message: dgettext_noop("errors", "is to be higher than the price, or empty")}
  end

  @doc "Whether the price before is above the price. It is not where there is no price, or where they are in two currencies."
  @spec higher?(Money.t(), Money.t() | nil) :: boolean()
  def higher?(%Money{currency: currency} = before, %Money{currency: currency} = price),
    do: Amount.compare(before, price) == :gt

  def higher?(_before, _price), do: false
end
