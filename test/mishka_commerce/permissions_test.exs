# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.PermissionsTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Permissions
  alias MishkaCommerce.Resources.Fragments

  @fragments [
    catalogue: Fragments.CataloguePolicies,
    stock: Fragments.StockPolicies,
    order: Fragments.OrderPolicies,
    order_move: Fragments.OrderMovePolicies,
    order_place: Fragments.OrderPlacePolicies,
    order_cancel: Fragments.OrderCancelPolicies,
    refund: Fragments.RefundPolicies,
    delivery: Fragments.DeliveryPolicies,
    return: Fragments.ReturnPolicies,
    customer: Fragments.CustomerPolicies,
    discount: Fragments.DiscountPolicies,
    payment: Fragments.PaymentPolicies,
    payout: Fragments.PayoutPolicies,
    storefront: Fragments.StorefrontPolicies,
    settings: Fragments.SettingsPolicies,
    extend: Fragments.ExtendPolicies,
    developer: Fragments.DeveloperPolicies,
    store: Fragments.StorePolicies,
    plan: Fragments.PlanPolicies,
    erase: Fragments.ErasePolicies
  ]

  test "an install makes each name once, with a description" do
    names = Enum.map(Permissions.all(), &elem(&1, 0))

    assert names == Enum.uniq(names)
    assert Enum.all?(Permissions.all(), fn {_name, description} -> description != "" end)

    for area <- Permissions.areas(), name <- Permissions.names(area) do
      assert name in names
      assert String.ends_with?(name, ":#{area}")
    end
  end

  test "a role holds only names an install makes" do
    names = Enum.map(Permissions.all(), &elem(&1, 0))
    for {_role, held} <- Permissions.roles(), do: assert(held -- names == [])
  end

  test "each area's fragment asks for that area's two names" do
    assert Keyword.keys(@fragments) == Permissions.areas()

    for {area, fragment} <- @fragments do
      asked =
        fragment.spark_dsl_config()
        |> get_in([[:policies], :entities])
        |> Enum.flat_map(& &1.policies)
        |> Enum.flat_map(&List.wrap(&1.check_opts[:permissions]))

      assert asked == Permissions.names(area)
    end
  end
end
