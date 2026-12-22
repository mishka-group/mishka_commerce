# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.SettingsTest do
  # Not async: what a setting is, is known to the whole node.
  use MishkaCommerce.Test.Case, async: false

  alias MishkaCommerce.{Settings, Test}

  setup do
    kept = :persistent_term.get({MishkaCmsCore.Settings, :definitions}, {%{}, [], []})
    on_exit(fn -> :persistent_term.put({MishkaCmsCore.Settings, :definitions}, kept) end)
    :ok = Test.plug_in(MyShop.Settings)
    MishkaCmsCore.Settings.load_definitions()
    :ok
  end

  test "each store has its own answer" do
    kiln = world() |> store(:kiln) |> setting("commerce.my_shop.gift_wrap", true)
    assert Settings.get("commerce.my_shop.gift_wrap", site_id(kiln))

    matcha = store(kiln, :matcha)
    refute Settings.get("commerce.my_shop.gift_wrap", site_id(matcha))
  end
end
