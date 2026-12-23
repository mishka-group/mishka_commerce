# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.TryPlace do
  @moduledoc """
  Where "Try a cart" of the Shipping page sends its cart: a mishka_gervaz form of any country and a postcode. It is never
  saved. What is picked and typed goes to the page as `{:try_place, %{country: code, postcode: text}}`, each nil when it is
  empty, and the page asks what a buyer there would see.
  """

  use Ash.Resource, domain: MishkaCommerce, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Countries
  alias MishkaCommerceWeb.FormTemplates.TypedPick

  mishka_gervaz do
    form do
      identity do
        name :commerce_try_place
      end

      source do
        actions do
          create :choose
          read :read
        end

        access :update, false
      end

      fields do
        field :country, :select do
          mode :search
          page_size 20
          options &Countries.choices/0

          ui do
            label fn -> dgettext("mishka_gervaz", "Any other country") end
            placeholder fn -> dgettext("mishka_gervaz", "Search the countries") end
          end
        end

        field :postcode, :text do
          ui do
            label fn -> dgettext("mishka_gervaz", "Postcode") end
            placeholder "97214"
          end
        end
      end

      events do
        relation TypedPick.Relation
        validation TypedPick.Validation
        submit TypedPick.Submit
      end

      hooks do
        on_validate &MishkaCommerce.Delivery.TryPlace.placed/2
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    defaults [:read]

    create :choose do
      description "The place to try. Nothing is saved."
      accept [:country, :postcode]
      manual fn changeset, _context -> Ash.Changeset.apply_attributes(changeset) end
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :country, :string, public?: true
    attribute :postcode, :string, public?: true, constraints: [max_length: 20]
  end

  @doc "The form's `on_validate` hook: tells the page where the cart goes. The params stay as they are."
  @spec placed(map(), map()) :: map()
  def placed(%{"form" => %{} = typed} = params, _state) do
    send(
      self(),
      {:try_place, %{country: said(typed["country"]), postcode: said(typed["postcode"])}}
    )

    params
  end

  def placed(params, _state), do: params

  defp said(text) when is_binary(text) and text != "__nil__" do
    case String.trim(text) do
      "" -> nil
      text -> text
    end
  end

  defp said(_nothing), do: nil
end
