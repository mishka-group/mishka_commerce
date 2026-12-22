# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.TenantTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias MishkaCommerce.Pay.Tenant

  @id "0190a3c2-7d1e-7b3a-9c55-0d1f2e3a4b5c"

  test "a store has a name for each set of keys, and it is read back" do
    for set <- [:test, :live] do
      assert Tenant.parse(Tenant.name(@id, set)) == {:ok, %{site_id: @id, key_set: set}}
    end
  end

  test "another spelling of a store's id is that store's own" do
    assert {:ok, %{site_id: @id}} = Tenant.parse("commerce:#{String.upcase(@id)}:live")
  end

  test "every other shape is nobody" do
    for other <- [
          nil,
          :all,
          "",
          @id,
          "shop:#{@id}:live",
          "commerce:#{@id}",
          "commerce:#{@id}:",
          "commerce:#{@id}:LIVE",
          "commerce:#{@id}:live:",
          "commerce:#{@id}:live ",
          "commerce: #{@id}:live",
          "Commerce:#{@id}:live",
          "commerce:#{String.replace(@id, "-", "")}:live",
          "commerce:0123456789abcdef:live",
          "commerce:%:live"
        ] do
      assert Tenant.parse(other) == :error, "#{inspect(other)} was taken for a store"
    end
  end

  property "no text but a name of ours is a store" do
    check all(text <- string(:printable), not String.starts_with?(text, "commerce:")) do
      assert Tenant.parse(text) == :error
      assert Tenant.parse("commerce:" <> text) == :error
    end
  end

  test "an Ash tenant is a store's id or a name of ours" do
    assert Tenant.site_id(@id) == @id
    assert Tenant.site_id(Tenant.name(@id, :test)) == @id
    assert Tenant.site_id("shop:#{@id}:test") == nil
    assert Tenant.site_id(nil) == nil
  end
end
