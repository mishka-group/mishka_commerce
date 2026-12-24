# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Fragments.WebhookScreen do
  @moduledoc """
  The webhooks on Developers, a card each, and the form that adds one or changes which events it is told. The address of one that
  is there cannot be changed: another address is another webhook, with a secret of its own.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Parts.Extend.{HookCard, HookWords}
  alias MishkaCommerceWeb.Templates.{Actions, Gallery}

  mishka_gervaz do
    table do
      identity do
        name :commerce_webhooks
        route "/admin/dashboard/commerce/developers"
        stream_name :commerce_webhooks
      end

      source do
        actions do
          read :read
          get :read
          destroy :read
        end

        preload do
          always [:sent, :lost, :took, :last_state, :last_at]
        end
      end

      columns do
        default_sort inserted_at: :desc, id: :desc

        column :secret_url do
          static true

          requires [
            :secret_url,
            :events,
            :on,
            :off_why,
            :sent,
            :lost,
            :took,
            :last_state,
            :last_at,
            :inserted_at
          ]

          label fn -> dgettext("mishka_gervaz", "Address") end
        end
      end

      row_actions do
        action :switch do
          type Actions.Switch
          event "hook_switch"
          payload &HookWords.switch/1
        end

        action :test do
          type :event
          event "hook_test"

          ui do
            label fn -> dgettext("mishka_gervaz", "Send a test") end
            icon "send"
          end
        end

        action :events do
          type Actions.Opens
          event "hook_events"
          payload fn hook -> %{id: hook.id, window: "commerce-developers-hook"} end

          ui do
            label fn -> dgettext("mishka_gervaz", "Change the events") end
            icon "edit"
          end
        end

        action :renew do
          type :event
          event "hook_renew"

          ui do
            label fn -> dgettext("mishka_gervaz", "New secret") end
            icon "key"
          end
        end

        action :remove do
          type :event
          event "hook_remove"

          ui do
            label fn -> dgettext("mishka_gervaz", "Remove") end
            icon "trash"
          end
        end
      end

      pagination do
        type :load_more
        page_size 20

        ui do
          show_total false
        end
      end

      events do
        hooks MishkaCommerceWeb.Templates.Gate.Hooks
      end

      url_sync do
        enabled false
      end

      empty_state message: dgettext_noop("mishka_gervaz", "No webhook yet"), icon: "link"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template Gallery

        template_options card: HookCard,
                         entry: {HookWords, :entry},
                         columns: 1,
                         gap: 12,
                         plain: true,
                         testid: "commerce-developers-hooks",
                         row_label: {HookWords, :host},
                         empty_text: &HookWords.empty/0
      end
    end

    form do
      identity do
        name :commerce_webhook
      end

      source do
        actions do
          create :create
          update :update
          read :read
        end
      end

      layout do
        notice :signed do
          position :before_submit
          type :info
          visible &HookWords.new?/1
          content &HookWords.signed/0
        end
      end

      fields do
        field :secret_url, :text do
          max_length 200
          show_on :create

          ui do
            label fn -> dgettext("mishka_gervaz", "Address") end
            placeholder "https://your-server.example/hooks/commerce"

            description fn ->
              dgettext(
                "mishka_gervaz",
                "It starts with https://, so nobody can read the events on the way."
              )
            end
          end
        end

        field :events, :multi_select do
          required true
          default ["order.paid"]
          options &HookWords.choices/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Events to send") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Pick only what the other system needs. Every event is one more call to it."
              )
            end
          end
        end
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end
end
