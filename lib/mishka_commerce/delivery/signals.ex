# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Signals do
  @moduledoc """
  What a parcel tells the other resources of Commerce, inside the same transaction: the emails listen through a job (`MishkaCommerce.Mail.Moments`), and the
  returns will. Whoever asks another service hears `commerce:shipment:moved` after the commit instead.

  `from` is nil for a parcel that was just packed. A signal of a test order says so, and nothing that counts listens to one.
  """

  use Ash.Signals

  signals do
    signal :shipment_moved do
      argument :shipment_id, :uuid, allow_nil?: false
      argument :order_id, :uuid, allow_nil?: false
      argument :test, :boolean, allow_nil?: false
      argument :from, :atom
      argument :to, :atom, allow_nil?: false
      argument :at, :utc_datetime_usec, allow_nil?: false
    end
  end
end
