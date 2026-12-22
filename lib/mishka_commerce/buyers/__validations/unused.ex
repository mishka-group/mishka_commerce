# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Validations.Unused do
  @moduledoc "A segment a discount is for is not deleted: the discount would be left to nobody."

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  @impl true
  def validate(%{data: segment, tenant: site_id}, _opts, _context) do
    case Ash.load!(segment, [:discounts_count], tenant: site_id, authorize?: false) do
      %{discounts_count: 0} ->
        :ok

      _used ->
        {:error,
         field: :id,
         message:
           dgettext_noop(
             "errors",
             "A discount is only for this segment. Pick another segment there, or none, then delete it."
           )}
    end
  end
end
