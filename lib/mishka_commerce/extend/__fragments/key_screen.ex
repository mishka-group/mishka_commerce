# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Fragments.KeyScreen do
  @moduledoc """
  The API keys on Developers: the list, and the form that makes one. The page asks before it revokes one, and shows the new key
  once (`MishkaCommerceWeb.Live.Admin.Dashboard.Developers.Index`).
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Parts.Extend.KeyCells
  alias MishkaCommerceWeb.Templates.MiniRows

  mishka_gervaz do
    table do
      identity do
        name :commerce_api_keys
        route "/admin/dashboard/commerce/developers"
        stream_name :commerce_api_keys
      end

      source do
        actions do
          read :read
          get :read
          destroy :read
        end

        preload do
          always [:live, :made_by]
        end
      end

      columns do
        default_sort inserted_at: :desc, id: :desc

        column :name do
          static true
          requires [:name, :last4, :live, :last_used_at, :inserted_at]
          label fn -> dgettext("mishka_gervaz", "Key") end
          render &KeyCells.name/1

          ui do
            width "minmax(0,1.25fr)"
            extra %{phone: :title}
          end
        end

        column :rights do
          static true
          requires [:rights]
          label fn -> dgettext("mishka_gervaz", "What it may do") end
          render &KeyCells.rights/1

          ui do
            width "minmax(0,1.5fr)"
            extra %{phone: :line}
          end
        end

        column :made_by do
          static true
          requires [:made_by, :inserted_at]
          label fn -> dgettext("mishka_gervaz", "Made by") end
          render &KeyCells.made/1

          ui do
            width "150px"
          end
        end

        column :last_used_at do
          static true
          requires [:last_used_at, :ends_at, :live, :inserted_at]
          label fn -> dgettext("mishka_gervaz", "Last used") end
          render &KeyCells.used/1

          ui do
            width "128px"
          end
        end
      end

      row_actions do
        actions_layout do
          width "92px"
        end

        action :revoke do
          type :event
          event "key_revoke"

          ui do
            label fn -> dgettext("mishka_gervaz", "Revoke") end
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

      empty_state message: dgettext_noop("mishka_gervaz", "No key opens this store"),
                  icon: "key"

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MiniRows

        template_options testid: "commerce-developers-keys",
                         min_width: 860,
                         row_label: :name,
                         empty_text: &KeyCells.empty/0,
                         more: &KeyCells.more/0
      end
    end

    form do
      identity do
        name :commerce_api_key
      end

      source do
        actions do
          create :create
          read :read
        end

        access :update, false
      end

      layout do
        notice :once do
          position :before_submit
          type :info
          content &KeyCells.once/0
        end
      end

      fields do
        field :name, :text do
          max_length 40

          ui do
            label fn -> dgettext("mishka_gervaz", "Name") end

            placeholder fn ->
              dgettext("mishka_gervaz", "What will use it, such as Stock sync")
            end
          end
        end

        field :rights, :multi_select do
          required true
          default ["orders:read"]
          options &KeyCells.choices/1

          ui do
            label fn -> dgettext("mishka_gervaz", "What it may do") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Give a key only what its job needs. Reading is safer than changing."
              )
            end
          end
        end

        field :days, :select do
          virtual true
          default "90"
          options &KeyCells.ends/1

          ui do
            label fn -> dgettext("mishka_gervaz", "When it ends") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "A key that ends has to be made again. That is safer for a script someone may forget."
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
