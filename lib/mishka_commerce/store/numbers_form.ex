# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.NumbersForm do
  @moduledoc """
  What the next order numbers of a store start with, `KC` of `KC-1002`: a form over the store's profile, with no
  table of its own. It saves through `:renumber` of `MishkaCommerce.Store.StoreProfile`. The number itself is
  counted by the orders and is in no form.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Store.Changes.ToProfile
  alias MishkaCommerce.Store.Preparations.FromProfile

  mishka_gervaz do
    form do
      identity do
        name :order_numbers
      end

      source do
        actions do
          update :save
          read :read
        end

        access :create, false
      end

      fields do
        field :order_prefix, :text do
          required true
          max_length 4

          ui do
            label fn -> dgettext("mishka_gervaz", "Prefix") end

            description fn ->
              dgettext("mishka_gervaz", "Two to four letters or digits.")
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
      accept [:order_prefix]

      validate match(:order_prefix, ~r/\A[A-Za-z0-9]{2,4}\z/),
        message: dgettext_noop("errors", "Use two to four letters or digits, with no space.")

      manual {ToProfile, action: :renumber}
    end
  end

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    attribute :id, :uuid, primary_key?: true, allow_nil?: false, public?: true
    attribute :version, :integer, public?: true, writable?: false
    attribute :order_prefix, :string, allow_nil?: false, public?: true
  end
end
