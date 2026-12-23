# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Fragments.SettingsForm do
  @moduledoc """
  "Settings in <store>", the form of One plugin: a control for each field of the struct the plugin named, and no word of the
  plugin's in Commerce. A saved secret is never drawn (`MishkaCommerceWeb.FieldTypes.StructFields`).
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FieldTypes.StructFields
  alias MishkaCommerceWeb.Parts.Extend.PluginWords

  mishka_gervaz do
    form do
      identity do
        name :plugin_settings
      end

      source do
        actions do
          create :create
          update :update
          read :read
        end
      end

      groups do
        group :all do
          fields [:plugin, :values]

          ui do
            columns 1
          end
        end
      end

      fields do
        field :plugin, :hidden do
          show_on :create
        end

        field :values, StructFields do
          options &PluginWords.settings/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Settings") end
          end
        end
      end

      submit do
        create do
          label fn -> dgettext("mishka_gervaz", "Save") end
          loading_label fn -> dgettext("mishka_gervaz", "Saving…") end
        end

        update do
          label fn -> dgettext("mishka_gervaz", "Save") end
          loading_label fn -> dgettext("mishka_gervaz", "Saving…") end
        end
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end
end
