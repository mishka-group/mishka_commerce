# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Fragments.WayForm do
  @moduledoc "The form of what a buyer who pays by hand is told (`MishkaCommerce.Pay.Way`)."

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  mishka_gervaz do
    form do
      identity do
        name :pay_way_text
      end

      source do
        actions do
          update :write_buyer_text
          read :read
        end

        access :create, false
      end

      fields do
        field :buyer_text, :textarea do
          max_length 400

          ui do
            rows 5
            label fn -> dgettext("mishka_gervaz", "Text at the checkout and in the email") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Tell the buyer how to pay, such as your bank account. Leave it empty for Commerce's own words."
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
