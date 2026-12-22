# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Domain do
  @moduledoc "Store profiles and the saved views of their lists, as `MishkaCommerce` takes them in."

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

    resource MishkaCommerce.Store.SavedView do
      define :saved_views, action: :of_page, args: [:page]
      define :master_saved_views, action: :master_of_page, args: [:page]
      define :save_view, action: :save
      define :master_save_view, action: :master_save
      define :remove_view, action: :remove
      define :master_remove_view, action: :master_remove
    end
  end
end
