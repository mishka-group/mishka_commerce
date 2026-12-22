# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.CodesForm do
  @moduledoc """
  "Make many codes" of a discount: a form with no table of its own over `:make_codes`. The page hands the discount
  (`defaults={%{discount_id: id, site_id: site_id, prefix: "MAKERS"}}`); with a prefix there already it is not asked again.

  The saved form's `count` is how many were made.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    authorizers: [Ash.Policy.Authorizer],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Offers.Changes.MakeForForm
  alias MishkaCommerceWeb.Parts.Offers.CodeWords

  mishka_gervaz do
    form do
      identity do
        name :commerce_discount_codes
      end

      source do
        actions do
          create :make
          read :read
        end

        access :update, false
      end

      layout do
        notice :made do
          position :before_groups
          type :info
          visible &CodeWords.more?/1
          content &CodeWords.made/1
        end

        notice :file do
          position :before_submit
          type :neutral
          content &CodeWords.file/1
        end
      end

      fields do
        field :prefix, :text do
          max_length 10
          visible &CodeWords.first?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Prefix") end
            placeholder "MAKERS"

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Each code is the prefix, a dash and six letters and digits nobody can guess."
              )
            end
          end
        end

        field :count, :number do
          required true
          default 100
          min 1
          max 5_000

          ui do
            label fn -> dgettext("mishka_gervaz", "How many") end

            description fn ->
              dgettext("mishka_gervaz", "At most 5,000 codes for one discount.")
            end
          end
        end
      end

      hooks do
        before_save &CodeWords.put/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    defaults [:read]

    create :make do
      description "Makes the codes of the discount the page handed."
      primary? true
      accept [:discount_id, :prefix, :count]
      manual MakeForForm
    end
  end

  policies do
    policy always() do
      authorize_if {AccessPermissions,
                    permissions: [
                      "admin:dashboard:commerce:discount",
                      "admin:api:commerce:discount"
                    ]}
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    uuid_primary_key :id
    attribute :discount_id, :uuid, public?: true, allow_nil?: false
    attribute :prefix, :string, public?: true, constraints: [max_length: 10]

    attribute :count, :integer,
      public?: true,
      allow_nil?: false,
      default: 100,
      constraints: [min: 1, max: 5_000]
  end
end
