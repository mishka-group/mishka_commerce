# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Fragments.FlowForm do
  @moduledoc "The form of a step on the page Order flow: a new one of the store's own, or the name, the team and the target of any."

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FieldTypes.Whole
  alias MishkaCommerceWeb.Parts.Orders.FlowFields

  mishka_gervaz do
    form do
      identity do
        name :commerce_flow_step
      end

      source do
        actions do
          create {:master_add, :add}
          update :update
          read :read
        end

        preload do
          always [:first_label]
        end
      end

      fields do
        field :name, :text do
          max_length 24

          ui do
            span 2
            label fn -> dgettext("mishka_gervaz", "Name") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as Quality check") end
            description &FlowFields.name_help/1
          end
        end

        field :after, :select do
          virtual true
          show_on :create
          required true
          options &FlowFields.places/1

          ui do
            label fn -> dgettext("mishka_gervaz", "It comes after") end
          end
        end

        field :who, :select do
          required true
          options &FlowFields.teams/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Who does it") end
          end
        end

        field :target_hours, Whole do
          required true
          min 0
          max 720

          ui do
            label fn -> dgettext("mishka_gervaz", "Should be done within, in hours") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "How long an order may wait for this step. 0 means it may take any time."
              )
            end
          end
        end
      end

      hooks do
        on_error &MishkaCommerceWeb.FormTemplates.Meanwhile.on_error/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end
end
