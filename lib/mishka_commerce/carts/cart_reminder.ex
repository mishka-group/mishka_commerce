# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.CartReminder do
  @moduledoc """
  One reminder of a left cart: which one it was, who sent it, and the letter it went by (`MishkaCommerce.Carts.Reminding`).

  The database holds one row for each `nth` of a cart, so two nodes, a job that runs again and a person who presses at the same moment send
  one. It is written in one transaction with its letter. `key` opens the cart from the email (`MishkaCommerce.Carts.Back`), and `opened_at` says
  that somebody did.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    fragments: [MishkaCommerce.Resources.Fragments.OrderPolicies]

  alias MishkaCmsCore.Accounts.User
  alias MishkaCommerce.Carts.Cart
  alias MishkaCommerce.Mail.Letter
  alias MishkaCommerce.Resources.Changes.LinkKey

  postgres do
    table "mishka_commerce_cart_reminders"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
      reference :cart, on_delete: :delete
      reference :letter, on_delete: :nilify
      reference :person, on_delete: :nilify
    end
  end

  actions do
    read :read do
      description "The reminders of the store's carts."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    create :system_note do
      description "Writes down that a reminder goes, before its letter is there."
      primary? true
      accept [:cart_id, :nth, :email, :by, :person_id, :code]
      change LinkKey
    end

    update :system_letter do
      description "Names the letter it goes by."
      primary? true
      accept [:letter_id]
    end

    update :system_opened do
      description "Somebody followed its link."
      change set_attribute(:opened_at, &DateTime.utc_now/0)
    end
  end

  policies do
    policy action([:system_note, :system_letter, :system_opened]) do
      forbid_if always()
    end
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :nth, :integer do
      allow_nil? false
      public? true
      constraints min: 1, max: 3
      description "The first, the second or the last."
    end

    attribute :email, :string, allow_nil?: false, public?: true, constraints: [max_length: 80]

    attribute :by, :atom do
      allow_nil? false
      public? true
      constraints one_of: [:rule, :person]
    end

    attribute :code, :string, public?: true, constraints: [max_length: 100]
    attribute :key, :string, allow_nil?: false, sensitive?: true, writable?: false
    attribute :opened_at, :utc_datetime_usec, public?: true
    create_timestamp :inserted_at, public?: true
  end

  relationships do
    belongs_to :cart, Cart, allow_nil?: false, attribute_public?: true
    belongs_to :letter, Letter, attribute_public?: true
    belongs_to :person, User, domain: MishkaCmsCore.Accounts
  end

  identities do
    identity :one_each, [:cart_id, :nth]
    identity :by_key, [:key]
  end
end
