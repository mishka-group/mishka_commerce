# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.TagForm do
  @moduledoc """
  One tag for one customer or for all the picked ones: a form with no table of its own. The page hands the
  customers (`defaults={%{customer_ids: ids}}`); the ones who have the tag already are left as they are.

  It is all or nothing, and the saved form's `tagged_ids` are the customers who got the tag now, so an Undo
  takes it off those and nobody else.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Buyers.Fragments.FormPolicies],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Buyers.Changes.TagMany

  mishka_gervaz do
    form do
      identity do
        name :commerce_customer_tag
      end

      source do
        actions do
          create :add
          read :read
        end

        access :update, false
      end

      fields do
        field :tag, :text do
          required true
          max_length 24

          ui do
            label fn -> dgettext("mishka_gervaz", "Tag") end
            placeholder fn -> dgettext("mishka_gervaz", "Such as Studio") end
          end
        end
      end

      hooks do
        before_save &MishkaCommerce.Buyers.FormCustomer.put/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    defaults [:read]

    create :add do
      description "Adds the tag to the customers the page picked."
      primary? true
      accept [:tag, :customer_ids]
      manual TagMany
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :tag, :string, public?: true, allow_nil?: false, sensitive?: true
    attribute :customer_ids, {:array, :uuid}, public?: true, allow_nil?: false
    attribute :tagged_ids, {:array, :uuid}, writable?: false, default: []
  end
end
