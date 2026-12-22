# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Validations.PreOrder do
  @moduledoc """
  A product sold ahead says the day it ships by: today or later, today being the store's own day. A day
  that has gone by since stands until one of the two is changed.
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset

  @impl true
  def validate(changeset, _opts, _context) do
    case Enum.any?(
           [:sold_out_way, :pre_order_ship_by],
           &Changeset.changing_attribute?(changeset, &1)
         ) do
      true -> shipped_by(changeset)
      false -> :ok
    end
  end

  defp shipped_by(changeset) do
    way = Changeset.get_attribute(changeset, :sold_out_way)
    by = Changeset.get_attribute(changeset, :pre_order_ship_by)

    case {way, by} do
      {:pre_order, nil} -> refuse(dgettext_noop("errors", "is needed for a product sold ahead"))
      {:pre_order, by} -> ahead(by, today(changeset))
      _another -> :ok
    end
  end

  defp ahead(by, today) do
    case Date.before?(by, today) do
      true -> refuse(dgettext_noop("errors", "is to be today or later"))
      false -> :ok
    end
  end

  defp refuse(message), do: {:error, field: :pre_order_ship_by, message: message}

  defp today(changeset) do
    site_id = changeset.tenant || Changeset.get_attribute(changeset, :site_id)
    %{time_zone: zone} = MishkaCommerce.public_store_profile!(tenant: site_id)
    zone |> DateTime.now!() |> DateTime.to_date()
  end
end
