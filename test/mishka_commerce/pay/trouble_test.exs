# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.TroubleTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Pay.Trouble
  alias MishkaPay.Errors.Rejected

  test "keys the provider does not take are said, with where to repair them" do
    name = Trouble.of(%Rejected{status: 401})
    assert name in Trouble.names()
    refute Trouble.passes?(name)
    assert Trouble.sentence(name) =~ "does not accept the keys"
    assert Trouble.sentence(name) =~ "Payments"
    refute Trouble.sentence(name) == Trouble.sentence(Trouble.of(%Rejected{status: 402}))
  end
end
