# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.ApplicationTest do
  # Not async: what types Ash knows is known to the whole node.
  use ExUnit.Case, async: false

  import Ash.Expr

  alias MishkaCmsCore.Runtime.Handlers.BootHandler

  test "inside a host that names nothing, Ash adds money in memory" do
    kept = Application.get_env(:ash, :known_types)
    on_exit(fn -> Application.put_env(:ash, :known_types, kept) end)

    Application.put_env(:ash, :known_types, [Ash.Type.Decimal])
    MishkaCommerce.Application.know_money()
    MishkaCommerce.Application.know_money()

    assert Application.get_env(:ash, :known_types) == [Ash.Type.Decimal, AshMoney.Types.Money]
    assert {:ok, %Money{}} = eval(expr(^Money.new(:USD, 1) + ^Money.new(:USD, 2)))
  end

  test "a host's database gets the type of money by what Commerce declares" do
    assert AshMoney.AshPostgresExtension in BootHandler.postgres_extensions([], [
             :mishka_commerce
           ])
  end
end
