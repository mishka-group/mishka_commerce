# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Changes.RefundsSeen do
  @moduledoc """
  A refund that was sent is counted by us until the provider's own sum has it (`MishkaCommerce.Pay.Refunding`). An
  answer the provider was asked for after the refund was made has it, so in the transaction that writes that answer
  the refund is counted no more.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Pay.Refunding

  @impl true
  def change(changeset, _opts, _context),
    do: Changeset.after_action(changeset, fn _changeset, payment -> Refunding.seen(payment) end)
end
