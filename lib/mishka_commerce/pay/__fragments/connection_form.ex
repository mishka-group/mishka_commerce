# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Fragments.ConnectionForm do
  @moduledoc """
  The two forms of `MishkaCommerce.Pay.Connection`: "Connect a provider", which asks for one set of keys, that of the mode
  the store starts in, and "Keys", which has both sets apart.

  A key that is saved is never drawn: its box is empty and says that one is saved
  (`MishkaCommerceWeb.FieldTypes.StructFields`). What each box is called, and where to find the key, are the provider's own
  words (`MishkaCommerceWeb.Parts.Pay.ConnectWords`).
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FieldTypes.{ChoiceCards, StructFields}
  alias MishkaCommerceWeb.FormTemplates.Chosen
  alias MishkaCommerceWeb.Parts.Pay.ConnectWords

  mishka_gervaz do
    form do
      identity do
        name :pay_connection
      end

      source do
        actions do
          create :connect
          update :save_keys
          read :read
        end
      end

      layout do
        notice :nothing_left do
          position :before_groups
          type :info
          visible &ConnectWords.nothing_left?/1
          content &ConnectWords.nothing_left/0
        end

        notice :no_keys do
          position :before_submit
          type :neutral
          visible &ConnectWords.no_keys?/1
          content &ConnectWords.no_keys/0
        end
      end

      groups do
        group :which do
          fields [:provider, :mode]

          ui do
            columns 1
          end
        end

        group :test do
          fields [:test_keys]

          ui do
            columns 1
          end
        end

        group :live do
          fields [:live_keys]

          ui do
            columns 1
          end
        end
      end

      fields do
        field :provider, ChoiceCards do
          required true
          show_on :create
          options &ConnectWords.providers/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Provider") end
          end
        end

        field :mode, :choice_cards do
          show_on :create
          default :test
          visible &ConnectWords.asks_mode?/1
          options &ConnectWords.modes/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Start in") end
          end
        end

        field :test_keys, StructFields do
          visible &ConnectWords.asks?(&1, :test)
          options &ConnectWords.keys(&1, :test)

          ui do
            label fn -> dgettext("mishka_gervaz", "Test keys: no real money moves") end
          end
        end

        field :live_keys, StructFields do
          visible &ConnectWords.asks?(&1, :live)
          options &ConnectWords.keys(&1, :live)

          ui do
            label fn -> dgettext("mishka_gervaz", "Live keys: real money") end
          end
        end
      end

      events do
        submit Chosen.Submit
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end
end
