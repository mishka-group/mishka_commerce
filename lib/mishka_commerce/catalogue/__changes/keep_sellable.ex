# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.KeepSellable do
  @moduledoc """
  Refuses a write that would leave a live product without what a buyer needs
  (`MishkaCommerce.Catalogue.Sellable`). It looks at the rows as they are at the end of the write, so it
  holds whatever the write changed.
  """

  use Ash.Resource.Change

  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerce.Catalogue.Sellable

  @impl true
  def change(changeset, _opts, _context) do
    Ash.Changeset.after_action(changeset, fn
      _changeset, %{status: :live} = product -> kept(product, Sellable.missing(product))
      _changeset, product -> {:ok, product}
    end)
  end

  defp kept(product, []), do: {:ok, product}

  defp kept(_product, missing),
    do: {:error, Ash.Error.to_error_class(Enum.map(missing, &InvalidAttribute.exception/1))}
end
