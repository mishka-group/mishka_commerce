# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Domain do
  @moduledoc """
  The carts area's part of the domain (`MishkaCommerce`): its resources, their code interface and their
  JSON:API routes. A visitor reads and changes their cart through `MishkaCommerce.Carts` alone.
  """

  use Spark.Dsl.Fragment, of: Ash.Domain

  resources do
    resource MishkaCommerce.Carts.Cart do
      define :list_carts, action: :read
      define :get_cart, action: :read, get_by: [:id]
      define :remind_cart, action: :remind, args: [{:optional, :code}]
      define :remove_cart, action: :remove
    end

    resource MishkaCommerce.Carts.CartLine
    resource MishkaCommerce.Carts.CartReminder
    resource MishkaCommerce.Carts.CodeForm
  end
end
