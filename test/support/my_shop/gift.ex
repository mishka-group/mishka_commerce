# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.Gift do
  @moduledoc "A gift of the shop: what it costs, and its wrapping, which is never below zero."

  use Ash.Resource, domain: MyShop.Gifts

  actions do
    create :create, accept: [:price, :wrapping]
    update :change, accept: [:price]
  end

  attributes do
    uuid_primary_key :id
    attribute :price, MishkaCommerce.Amount, public?: true
    attribute :wrapping, MishkaCommerce.Amount, public?: true, constraints: [min: 0]
  end
end

defmodule MyShop.Gifts do
  @moduledoc "The records of the package itself."

  use Ash.Domain, validate_config_inclusion?: false

  resources do
    resource MyShop.Gift
  end
end
