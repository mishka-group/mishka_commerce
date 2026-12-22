# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Columns.Store do
  @moduledoc """
  The store a row belongs to, for a master on All stores. The column says when it is shown and reads
  the site with the rows, so it costs no query of its own:

      column :store do
        static true
        requires [:site_id]
        visible &MishkaGervaz.Table.Templates.Shared.across_tenants?/1
        ui do
          type MishkaCommerceWeb.Templates.Columns.Store
          extra %{phone: :line}
        end
      end

  with `preload do master [:site] end` in the table's `source`.
  """

  @behaviour MishkaGervaz.Table.Behaviours.ColumnType
  use Phoenix.Component

  alias MishkaCmsCoreWeb.Templates.SiteCell
  alias MishkaCommerceWeb.Components

  @impl true
  def render(_value, _column, record, _ui) do
    assigns = %{__changed__: nil, name: SiteCell.name(record)}

    ~H"""
    <Components.store_label name={@name} />
    """
  end
end
