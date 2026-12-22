# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Domain do
  @moduledoc "The store area's part of the domain (`MishkaCommerce`): the store's profile."

  use Spark.Dsl.Fragment, of: Ash.Domain

  resources do
    resource MishkaCommerce.Store.StorePick
    resource MishkaCommerce.Store.IoRequest

    resource MishkaCommerce.Store.StoreProfile do
      define :store_profile, action: :current
      define :public_store_profile, action: :public_current
      define :update_store_profile, action: :update
      define :set_up_store, action: :system_set_up
    end
  end
end
