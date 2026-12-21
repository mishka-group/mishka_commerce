# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.StorePickTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Store.StorePick

  test "a pick is told to the page, and clearing it is not a pick" do
    params = &%{"_target" => ["form", "site_id"], "form" => %{"site_id" => &1}}

    assert StorePick.picked(params.("a-site"), %{}) == params.("a-site")
    assert_received {:store_picked, "a-site"}

    for nothing <- ["", "__nil__", nil], do: StorePick.picked(params.(nothing), %{})
    refute_received {:store_picked, _}
  end
end
