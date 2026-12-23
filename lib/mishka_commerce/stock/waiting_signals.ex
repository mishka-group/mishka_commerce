# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.WaitingSignals do
  @moduledoc """
  What the stock tells the other resources of Commerce about the buyers who wait for a product, inside the same transaction. The
  emails listen (`MishkaCommerce.Mail.Moments`): `buyer_asked` when somebody typed an address that has to be confirmed first,
  `buyer_waited` when the product is there for one who confirmed.

  Neither has the address. Whoever writes reads it as the email leaves (`MishkaCommerce.Stock.letter/2`).
  """

  use Ash.Signals

  signals do
    signal :buyer_asked do
      argument :request_id, :uuid, allow_nil?: false
      argument :at, :utc_datetime_usec, allow_nil?: false
    end

    signal :buyer_waited do
      argument :request_id, :uuid, allow_nil?: false
      argument :at, :utc_datetime_usec, allow_nil?: false
    end
  end
end
