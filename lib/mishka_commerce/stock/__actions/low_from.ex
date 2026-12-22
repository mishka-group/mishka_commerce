# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Actions.LowFrom do
  @moduledoc """
  Writes the number a variant is low from where it lives, on the variant
  (`MishkaCommerce.Catalogue.Variant`), as its own action does: in its history, and refused when somebody else
  changed the variant meanwhile. The person needs the stock's permission, which the action on the shelf asked.
  """

  use Ash.Resource.ManualUpdate

  alias MishkaCommerce.Catalogue.Variant
  alias MishkaCommerce.Stock.Signals

  @impl true
  def update(%{data: %{id: id, site_id: site_id} = shelf} = changeset, _opts, %{actor: actor}) do
    low_from = Ash.Changeset.get_attribute(changeset, :low_from)
    opts = [tenant: site_id, actor: actor, authorize?: false]

    with {:ok, variant} <- Ash.get(Variant, id, opts),
         {:ok, variant} <- MishkaCommerce.set_low_mark(variant, low_from, opts) do
      Signals.look([id], site_id)
      {:ok, %{shelf | low_from: variant.low_from, version: variant.version}}
    end
  end
end
