# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Domain do
  @moduledoc "Store profiles, the currencies a store shows its prices in and the saved views of its lists, as `MishkaCommerce` takes them in."

  use Spark.Dsl.Fragment, of: Ash.Domain

  resources do
    resource MishkaCommerce.Store.StorePick
    resource MishkaCommerce.Store.IoRequest

    resource MishkaCommerce.Store.StoreProfile do
      define :store_profile, action: :current
      define :store_profiles_of_every_store, action: :master_read
      define :public_store_profile, action: :public_current
      define :update_store_profile, action: :update
      define :set_up_store, action: :system_set_up
      define :renumber_store, action: :renumber
      define :set_store_goal, action: :set_goal
      define :change_store_currency, action: :change_currency
      define :pause_store, action: :pause
      define :open_store, action: :open
    end

    resource MishkaCommerce.Store.ShownCurrency do
      define :shown_currencies, action: :public_list
      define :shown_currency, action: :read, get_by: [:id]
      define :show_currency, action: :create
      define :set_currency_rate, action: :update
      define :switch_currency, action: :switch
      define :remove_currency, action: :destroy
    end

    resource MishkaCommerce.Store.SettingChange do
      define :record_setting_change, action: :record
    end

    resource MishkaCommerce.Store.Mailbox do
      define :stop_emails, action: :public_stop, args: [:key]
      define :allow_emails, action: :public_allow, args: [:key]
    end

    resource MishkaCommerce.Store.NumbersForm
    resource MishkaCommerce.Store.GoalForm
    resource MishkaCommerce.Store.CurrencyForm
    resource MishkaCommerce.Store.Rule
    resource MishkaCommerce.Store.ShopLanguage
    resource MishkaCommerce.Store.MissingText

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
