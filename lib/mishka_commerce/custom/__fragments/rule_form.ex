# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Fragments.RuleForm do
  @moduledoc """
  The form of a rule on the page Rules: when, if, then. What can be asked and done follows the event that is chosen, and while it is
  filled in the form says on how many of the last records it would have run (`MishkaCommerceWeb.Parts.Custom.RuleWords.fits/2`).
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FieldTypes.RuleRows
  alias MishkaCommerceWeb.Parts.Custom.RuleWords

  mishka_gervaz do
    form do
      identity do
        name :commerce_rule
      end

      source do
        actions do
          create {:master_add, :add}
          update :update
          read :read
        end
      end

      layout do
        notice :fits do
          position :before_submit
          render &RuleWords.fits/2
        end
      end

      fields do
        field :name, :text do
          required true
          max_length 60

          ui do
            label fn -> dgettext("mishka_gervaz", "Name, for your team") end

            placeholder fn ->
              dgettext("mishka_gervaz", "Such as Check a large order by hand")
            end
          end
        end

        field :event, :select do
          required true
          options &RuleWords.events/1

          ui do
            label fn -> dgettext("mishka_gervaz", "When") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "An event of Commerce. A webhook can listen to the same list."
              )
            end
          end
        end

        field :conditions, RuleRows do
          options &RuleWords.asked/1

          ui do
            label fn -> dgettext("mishka_gervaz", "If") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Up to three, and all of them must hold. With none the rule runs each time."
              )
            end

            extra %{most: 3, joined: gettext_noop("And")}
          end
        end

        field :steps, RuleRows do
          required true
          options &RuleWords.done/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Then") end

            description fn ->
              dgettext("mishka_gervaz", "Up to three. They are done one after the other.")
            end

            extra %{most: 3, joined: gettext_noop("And then"), says: :steps}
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
