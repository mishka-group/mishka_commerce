# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Calculations.ShopFields do
  @moduledoc """
  What a visitor reads of the custom fields of a record: those the store put on the shop, in the language asked for
  (`MishkaCommerce.Custom.Fields.on_shop/5`). The record's whole `custom` stays with the store's own people.
  """

  use Ash.Resource.Calculation

  alias MishkaCommerce.Custom.Fields

  @impl true
  def load(_query, _opts, _context), do: [:site_id, :on_shop]

  @impl true
  def calculate(records, opts, %{arguments: arguments}) do
    found =
      records
      |> Enum.group_by(& &1.site_id)
      |> Enum.map(&of_store(&1, opts[:record], arguments[:language]))
      |> Enum.reduce(%{}, &Map.merge/2)

    Enum.map(records, &Map.get(found, &1.id, []))
  end

  defp of_store({site_id, records}, record, language),
    do: Fields.on_shop(records, record, Fields.all(site_id), site_id, language)
end
