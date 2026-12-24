# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Domain do
  @moduledoc """
  The extend area's part of the domain (`MishkaCommerce`): its resources, their code interface and their
  JSON:API routes.
  """

  use Spark.Dsl.Fragment, of: Ash.Domain

  resources do
    resource MishkaCommerce.Extend.PluginRow do
      define :plugins, action: :read
      define :plugin, action: :read, get_by: [:id], not_found_error?: false
    end

    resource MishkaCommerce.Extend.PluginDay do
      define :plugin_month, action: :last_month
      define :every_plugin_day, action: :master_read
    end

    resource MishkaCommerce.Extend.PluginSettings do
      define :plugin_settings, action: :of_plugin, args: [:plugin], not_found_error?: false
      define :keep_plugin_settings, action: :create
      define :change_plugin_settings, action: :update
    end

    resource MishkaCommerce.Extend.ApiKey do
      define :api_keys, action: :read
      define :api_key, action: :read, get_by: [:id]
      define :make_api_key, action: :create
      define :revoke_api_key, action: :revoke
      define :api_key_by_hash, action: :system_by_hash, args: [:key_hash], not_found_error?: false
      define :note_api_key_used, action: :system_used
    end

    resource MishkaCommerce.Extend.Webhook do
      define :webhooks, action: :read
      define :webhook, action: :read, get_by: [:id]
      define :add_webhook, action: :create
      define :change_webhook, action: :update
      define :switch_webhook, action: :switch, args: [:on]
      define :renew_webhook_secret, action: :renew_secret
      define :remove_webhook, action: :remove
      define :webhooks_listening, action: :system_listening, args: [:event]
    end

    resource MishkaCommerce.Extend.Happening do
      define :happenings, action: :read
    end

    resource MishkaCommerce.Extend.WebhookDelivery do
      define :webhook_deliveries, action: :read
      define :webhook_delivery, action: :read, get_by: [:id]
      define :test_webhook, action: :send_test, args: [:webhook_id]
      define :send_webhook_again, action: :send_again
    end
  end
end
