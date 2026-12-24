# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.FieldValue do
  @moduledoc """
  What a record has in a custom field, once more: the record's own `custom` is what is true, and this is the copy a filter, a
  sort and a count ask, with an index for each (ADR 0065).

  The database writes it: a trigger on the table of each record that has fields (`MishkaCommerce.Custom.Helpers.Follow`) follows
  every write of `custom`, in its transaction, whoever makes it. No code writes here, and no action but a read is there.

  `words` is the value in small letters, its first 300: a text in every language it is said in, a day as `2026-12-02`, `true`,
  the id of a file. `number` is there for a number and an amount.

  ## Who reads it

  Nobody, whatever they hold. A record's values are read off the record, whose own policy and field policy decide. So a row is only
  reached beside a record somebody may read, and even there `words` and `number` are refused. An expression of our own
  (`MishkaCommerce.Custom.FieldConditions`) may ask them, a filter or a sort that came from outside may not, and a
  count is done as the system.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias MishkaCommerce.Buyers.Customer
  alias MishkaCommerce.Catalogue.{Collection, Product, Variant}
  alias MishkaCommerce.Custom.Field
  alias MishkaCommerce.Orders.Order

  postgres do
    table "mishka_commerce_field_values"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
      reference :field, on_delete: :delete
    end

    custom_indexes do
      index [:field_id, :words, :record_id], all_tenants?: true
      index [:field_id, :number, :record_id], all_tenants?: true
      index [:record_id], all_tenants?: true
    end
  end

  field_policies do
    private_fields :include

    field_policy [:words, :number] do
      forbid_if always()
    end

    field_policy :* do
      authorize_if always()
    end
  end

  actions do
    read :read do
      description "What the records of the store have in its fields."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end
  end

  policies do
    policy always() do
      description "Beside a record that may be read, and no other way."
      authorize_if accessing_from(Product, :field_values)
      authorize_if accessing_from(Variant, :field_values)
      authorize_if accessing_from(Collection, :field_values)
      authorize_if accessing_from(Order, :field_values)
      authorize_if accessing_from(Customer, :field_values)
    end

    policy always() do
      description "Of the reader's own store. A visitor and a master have none of their own, and read the store of the page."
      authorize_if expr(is_nil(^actor(:site_id)) or site_id == ^actor(:site_id))
    end
  end

  multitenancy do
    strategy :attribute
    attribute :site_id
    global? false
  end

  attributes do
    attribute :record_id, :uuid do
      allow_nil? false
      primary_key? true
      public? true
      description "The product, variant, order, customer or collection."
    end

    attribute :words, :string, sensitive?: true
    attribute :number, :decimal, sensitive?: true
  end

  relationships do
    belongs_to :site, MishkaCmsCore.Runtime.Site do
      domain MishkaCmsCore.Runtime
      allow_nil? false
    end

    belongs_to :field, Field do
      primary_key? true
      allow_nil? false
      attribute_public? true
    end
  end
end
