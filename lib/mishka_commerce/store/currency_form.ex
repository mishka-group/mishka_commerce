# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.CurrencyForm do
  @moduledoc """
  The currency a store charges in: a form over the store's profile, with no table of its own. It saves through
  `:change_currency` of `MishkaCommerce.Store.StoreProfile`, which refuses while the store holds an amount.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Store.Changes.ToProfile
  alias MishkaCommerce.Store.Preparations.FromProfile
  alias MishkaCommerceWeb.FormTemplates.TypedPick

  mishka_gervaz do
    form do
      identity do
        name :store_currency
      end

      source do
        actions do
          update :save
          read :read
        end

        access :create, false
      end

      fields do
        field :currency, :select do
          required true
          mode :search
          page_size 20
          options &MishkaCommerce.Helpers.Currencies.options/0

          ui do
            label fn -> dgettext("mishka_gervaz", "Currency") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Every price, order, refund and payout of the store is in it. With the first price it is fixed."
              )
            end
          end
        end
      end

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit TypedPick.Submit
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

  actions do
    read :read do
      description "The store's own, from its profile."
      primary? true
      prepare FromProfile
    end

    update :save do
      description "Saves it on the profile."
      primary? true
      require_atomic? false
      accept [:currency]

      manual {ToProfile, action: :change_currency}
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    attribute :id, :uuid, primary_key?: true, allow_nil?: false, public?: true
    attribute :version, :integer, public?: true, writable?: false
    attribute :currency, :string, allow_nil?: false, public?: true
  end
end
