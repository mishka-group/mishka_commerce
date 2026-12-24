# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

# One fragment for each kind of record that has custom fields, all of one shape, so the shape is written once.
# A resource names the fragment of its own table.
for {fragment, record} <- [
      {MishkaCommerce.Custom.Fragments.OnProducts, :product},
      {MishkaCommerce.Custom.Fragments.OnVariants, :variant},
      {MishkaCommerce.Custom.Fragments.OnOrders, :order},
      {MishkaCommerce.Custom.Fragments.OnCustomers, :customer},
      {MishkaCommerce.Custom.Fragments.OnCollections, :collection}
    ] do
  defmodule fragment do
    @moduledoc """
    What a resource needs to have the custom fields of its store (`MishkaCommerce.Custom.Field`), for a `#{inspect(record)}`:

        use Ash.Resource, fragments: [#{inspect(fragment)}], ...

    It gives the resource, beside the `custom` it has itself:

      * `:save_fields`, which writes `custom` alone, each value checked (`MishkaCommerce.Custom.Changes.KeepFields`);
      * `field_values`, the copy a filter and a sort ask (`MishkaCommerce.Custom.FieldValue`), which the
        database keeps whoever writes `custom`;
      * `on_shop`, the part of `custom` a visitor may read, for a page that loads it with the record;
      * `shop_fields`, what a visitor reads of them: the fields the store put on the shop and nothing else.
    """

    use Spark.Dsl.Fragment,
      of: Ash.Resource,
      authorizers: [Ash.Policy.Authorizer]

    alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
    alias MishkaCommerce.Custom.Calculations.ShopFields
    alias MishkaCommerce.Custom.Changes.{ForgetField, KeepFields}
    alias MishkaCommerce.Custom.FieldValue

    actions do
      update :save_fields do
        description "Writes what it has in the custom fields of the store. A field that is not named stays as it is."
        require_atomic? false
        accept [:custom]
        validate {TenantContext, require_master: false}
        change {KeepFields, record: record}
      end

      update :system_forget_field do
        description "Takes the value of a field that was deleted for good out of it."
        require_atomic? false
        accept []
        argument :key, :string, allow_nil?: false
        skip_global_validations? true
        change ForgetField
      end
    end

    policies do
      policy action(:system_forget_field) do
        forbid_if always()
      end
    end

    relationships do
      has_many :field_values, FieldValue, destination_attribute: :record_id
    end

    calculations do
      calculate :on_shop,
                :map,
                expr(
                  fragment(
                    """
                    (SELECT coalesce(jsonb_object_agg(held.key, held.value), '{}'::jsonb)
                       FROM jsonb_each(?) held
                       JOIN mishka_commerce_fields field
                         ON field.key = held.key AND field.site_id = ? AND field.record = ?
                      WHERE field.archived_at IS NULL AND 'shop' = ANY(field.places))
                    """,
                    custom,
                    site_id,
                    ^to_string(record)
                  )
                ) do
        public? false

        description "The part of `custom` whose fields the store put on the shop. The database leaves the rest out, so a row that a visitor's page holds never has it."
      end

      calculate :shop_fields, {:array, :map}, {ShopFields, record: record} do
        public? true
        filterable? false
        sortable? false
        argument :language, :string, allow_nil?: true

        description "`key`, `name`, `kind`, `value` and `said` of each custom field the store shows on the shop."
      end
    end
  end
end
