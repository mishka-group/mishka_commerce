# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.MergeForm do
  @moduledoc """
  Two customers who are one person, made into one: a form with no table of its own over
  `MishkaCommerce.Buyers.Customer.merge`.

  The page hands who it is about in the form's `defaults`: `one` and `other`, each as
  `MishkaCommerceWeb.Parts.Buyers.MergeWindow.person/2` makes them, with `one_id` and `other_id`. A page that
  knows only the first leaves `other` out and says `ask: true`: the form then has a picker, and tells the page
  `{:buyers_merge_with, id}` as somebody is picked, so the page can hand them too.

  The saved form's `kept_id` is the customer who stays.
  """

  use Ash.Resource,
    domain: MishkaCommerce,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Buyers.Fragments.FormPolicies],
    primary_read_warning?: false

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Buyers.Changes.MergeTwo
  alias MishkaCommerceWeb.FormTemplates.TypedPick
  alias MishkaCommerceWeb.Parts.Buyers.MergeWords

  mishka_gervaz do
    form do
      identity do
        name :commerce_customer_merge
      end

      source do
        actions do
          create :merge
          read :read
        end

        access :update, false
      end

      layout do
        notice :usual do
          position :before_groups
          type :info
          content &MergeWords.usual/1
        end

        notice :moves do
          position :before_submit
          type :neutral
          visible &MergeWords.known?/1
          content &MergeWords.moves/1
        end
      end

      groups do
        group :two do
          fields [:other_id, :keep, :email_of, :name_of]

          ui do
            columns 1
          end
        end
      end

      fields do
        field :other_id, :relation do
          required true
          resource MishkaCommerce.Buyers.Customer
          visible &MergeWords.asks?/1
          mode :search
          page_size 12
          load_action {:master_list, :list}
          load &MergeWords.others/2
          search_field :known_as
          display_field &MergeWords.other_label/1

          ui do
            label &MergeWords.other_field/0
            placeholder fn -> dgettext("mishka_gervaz", "Search a name or an email") end
            empty_text fn -> dgettext("mishka_gervaz", "No other customer matches") end
          end
        end

        field :keep, :choice_cards do
          options &MergeWords.keep_options/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Which one stays") end
          end
        end

        field :email_of, :choice_cards do
          default :stays
          options &MergeWords.email_options/1
          visible &MergeWords.known?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Email that is kept") end
          end
        end

        field :name_of, :choice_cards do
          default :stays
          options &MergeWords.name_options/1
          visible &MergeWords.known?/1

          ui do
            label fn -> dgettext("mishka_gervaz", "Name that is kept") end
          end
        end
      end

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit TypedPick.Submit
      end

      hooks do
        on_validate &MergeWords.picked/2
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

    create :merge do
      description "Merges the two, for good."
      primary? true
      accept [:one_id, :other_id, :keep, :email_of, :name_of]
      manual MergeTwo
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :one_id, :uuid, public?: true, allow_nil?: false
    attribute :other_id, :uuid, public?: true, allow_nil?: false

    attribute :keep, :atom do
      public? true
      allow_nil? false
      default :one
      constraints one_of: [:one, :other]
    end

    attribute :email_of, :atom do
      public? true
      allow_nil? false
      default :stays
      constraints one_of: [:stays, :goes]
    end

    attribute :name_of, :atom do
      public? true
      allow_nil? false
      default :stays
      constraints one_of: [:stays, :goes]
    end

    attribute :kept_id, :uuid, writable?: false
  end
end
