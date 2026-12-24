# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Signals do
  @moduledoc """
  What the buyers' resources tell the other resources of Commerce, inside the same transaction.

  `customer_merged` says that everything of `from_id` is now `to_id`'s. Each resource with rows of a customer
  listens to it, so a merge moves all of them or, when one fails, nothing:

      signals_in do
        from MishkaCommerce.Buyers.Signals do
          on :customer_merged, :system_move,
            read_action: :system_of_customer,
            args: [customer_id: :from_id],
            inputs: [customer_id: :to_id]
        end
      end

      update :system_move do
        accept [:customer_id]
      end

  The listeners run as the system: a person who may merge customers need not hold the permission of the
  orders that move. The action is named `system_`, so nobody else runs it. What a merge says it moves is
  `MishkaCommerce.Buyers.Merge.moves/2`, which gets one line beside each new listener.

  `credit_posted` says that a person of the store or a refund changed the store credit of a buyer: not that two customers became
  one, nor that an order spent it or gave it back.
  """

  use Ash.Signals

  signals do
    signal :customer_merged do
      argument :from_id, :uuid, allow_nil?: false
      argument :to_id, :uuid, allow_nil?: false
    end

    signal :credit_posted do
      argument :credit_id, :uuid, allow_nil?: false
      argument :customer_id, :uuid, allow_nil?: false
    end
  end
end
