# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Fragments.LetsGo do
  @moduledoc """
  What the lists of orders ask of a row in the database, written once for `MishkaCommerce.Orders.Order` and for the same rows as whoever packs reads them
  (`MishkaCommerce.Delivery.ToSend`), so the page Orders and the page Fulfilment count the same.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource

  calculations do
    calculate :cleared,
              :boolean,
              expr(
                payment_state in [:paid, :held, :on_delivery] or
                  (payment_state in [:part_paid, :partly_refunded] and
                     (not is_nil(goes_on_unpaid_at) or paid[:amount] >= total[:amount]))
              ) do
      description "Whether its money lets it go on, as `MishkaCommerce.Orders.Helpers.Path.cleared?/1` says of one order."
    end

    calculate :picked_up,
              :boolean,
              expr(not is_nil(fragment("(? ->> 'pickup_point_id')", delivery))) do
      description "Whether the buyer picks it up."
    end
  end
end
