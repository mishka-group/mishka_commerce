# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.ReaderTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.Helpers.Reader

  @store "0198c5a0-0000-7000-8000-000000000001"
  @other "0198c5a0-0000-7000-8000-000000000002"

  test "a person reads in their own store, and a master on All stores in every one" do
    assert Reader.opts(%{site_id: @store})[:tenant] == @store
    assert Reader.opts(%{site_id: nil})[:tenant] == nil
    assert Reader.action(@store, :read, :master_read) == :read
    assert Reader.action(nil, :read, :master_read) == :master_read
  end

  test "only a query of every store reads its related rows from every store" do
    assert Reader.over(Product, nil).context.shared.private.multitenancy == :bypass_all
    refute Map.has_key?(Reader.over(Product, @store).context, :shared)
  end

  test "a person writes as themselves, and in no store but their own" do
    user = %{site_id: @store}
    assert Reader.acting(user, @store) == [tenant: @store, actor: user]
    assert_raise FunctionClauseError, fn -> Reader.acting(user, @other) end
  end
end
