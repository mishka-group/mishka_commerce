# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Validations.OwnPrice do
  @moduledoc "Refuses a price typed on a set that follows its parts: the next change of a part would undo it."

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Catalogue.Product

  @impl true
  def validate(%{data: %{product_id: id, site_id: site_id}}, _opts, _context) do
    Product
    |> Ash.Query.filter(id == ^id and set_price_way == :parts and is_set)
    |> Ash.exists?(tenant: site_id, authorize?: false)
    |> case do
      true ->
        {:error,
         field: :price_minor, message: dgettext_noop("errors", "follows the parts of the set")}

      false ->
        :ok
    end
  end
end
