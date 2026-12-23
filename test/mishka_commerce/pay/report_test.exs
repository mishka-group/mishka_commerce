# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.ReportTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Shop

  alias MishkaCommerce.Pay.Report
  alias MishkaCommerce.Test.Provider

  test "a store's report has the payments of that store and of no other" do
    world = shop()
    paid(world, Provider.start(), opened(world))
    assert %{through: 1} = world |> site_id() |> Report.of() |> Report.sums()

    other = store(world, :matcha)
    assert %{groups: []} = Report.of(site_id(other))
  end
end
