# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

# One fragment for each permission area, all of one shape, so the shape is written once. A resource
# still names its fragment by its own module.
for {fragment, area, dashboard, api} <- [
      {MishkaCommerce.Resources.Fragments.CataloguePolicies, :catalogue,
       "admin:dashboard:commerce:catalogue", "admin:api:commerce:catalogue"},
      {MishkaCommerce.Resources.Fragments.StockPolicies, :stock, "admin:dashboard:commerce:stock",
       "admin:api:commerce:stock"},
      {MishkaCommerce.Resources.Fragments.OrderPolicies, :order, "admin:dashboard:commerce:order",
       "admin:api:commerce:order"},
      {MishkaCommerce.Resources.Fragments.OrderMovePolicies, :order_move,
       "admin:dashboard:commerce:order_move", "admin:api:commerce:order_move"},
      {MishkaCommerce.Resources.Fragments.OrderPlacePolicies, :order_place,
       "admin:dashboard:commerce:order_place", "admin:api:commerce:order_place"},
      {MishkaCommerce.Resources.Fragments.OrderCancelPolicies, :order_cancel,
       "admin:dashboard:commerce:order_cancel", "admin:api:commerce:order_cancel"},
      {MishkaCommerce.Resources.Fragments.RefundPolicies, :refund,
       "admin:dashboard:commerce:refund", "admin:api:commerce:refund"},
      {MishkaCommerce.Resources.Fragments.DeliveryPolicies, :delivery,
       "admin:dashboard:commerce:delivery", "admin:api:commerce:delivery"},
      {MishkaCommerce.Resources.Fragments.ReturnPolicies, :return,
       "admin:dashboard:commerce:return", "admin:api:commerce:return"},
      {MishkaCommerce.Resources.Fragments.CustomerPolicies, :customer,
       "admin:dashboard:commerce:customer", "admin:api:commerce:customer"},
      {MishkaCommerce.Resources.Fragments.DiscountPolicies, :discount,
       "admin:dashboard:commerce:discount", "admin:api:commerce:discount"},
      {MishkaCommerce.Resources.Fragments.PaymentPolicies, :payment,
       "admin:dashboard:commerce:payment", "admin:api:commerce:payment"},
      {MishkaCommerce.Resources.Fragments.PayoutPolicies, :payout,
       "admin:dashboard:commerce:payout", "admin:api:commerce:payout"},
      {MishkaCommerce.Resources.Fragments.StorefrontPolicies, :storefront,
       "admin:dashboard:commerce:storefront", "admin:api:commerce:storefront"},
      {MishkaCommerce.Resources.Fragments.SettingsPolicies, :settings,
       "admin:dashboard:commerce:settings", "admin:api:commerce:settings"},
      {MishkaCommerce.Resources.Fragments.ExtendPolicies, :extend,
       "admin:dashboard:commerce:extend", "admin:api:commerce:extend"},
      {MishkaCommerce.Resources.Fragments.DeveloperPolicies, :developer,
       "admin:dashboard:commerce:developer", "admin:api:commerce:developer"},
      {MishkaCommerce.Resources.Fragments.StorePolicies, :store, "admin:dashboard:commerce:store",
       "admin:api:commerce:store"},
      {MishkaCommerce.Resources.Fragments.PlanPolicies, :plan, "admin:dashboard:commerce:plan",
       "admin:api:commerce:plan"},
      {MishkaCommerce.Resources.Fragments.ErasePolicies, :erase, "admin:dashboard:commerce:erase",
       "admin:api:commerce:erase"}
    ] do
  defmodule fragment do
    @moduledoc """
    The tenancy and the policies of a resource of the area `#{area}`:

        use Ash.Resource, fragments: [#{inspect(fragment)}], ...

    It gives the resource:

      * the store it belongs to: multitenancy by `site_id`, never global, and the `site` relationship;
      * the area's permission, `#{dashboard}` or `#{api}`, for every read and write of the admin's.
        A visitor's, a buyer's and the system's actions are named for it and bring their own policy
        (`MishkaCommerce.Resources.Checks.AdminAction`);
      * the fence: a site's admin only its own store, a master any;
      * `:master_read` and `:master_get`, a master's reads across the stores. `:master_get` says so to what it loads
        beside the row too: an aggregate is given its tenant before the action's own `multitenancy` is read.

    A write twin for a master stays in the resource, which knows what it accepts, and names its two
    checks itself, since the permission check reads them off the action:

        create :master_create do
          accept [:site_id | @fields]
          validate {TenantContext, require_master: true}
          change TenantFromSite
        end
    """

    use Spark.Dsl.Fragment, of: Ash.Resource, authorizers: [Ash.Policy.Authorizer]

    alias MishkaCmsCore.Accounts.Checks.AccessPermissions
    alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
    alias MishkaCommerce.Resources.Checks.{AdminAction, Master, OwnStore}

    @names [dashboard, api]

    multitenancy do
      strategy :attribute
      attribute :site_id
      global? false
    end

    actions do
      read :master_read do
        description "Every store's rows, for a master."
        multitenancy :bypass_all
        pagination offset?: true, keyset?: true, required?: false, countable: true
        validate {TenantContext, require_master: true}
      end

      read :master_get do
        description "One row of any store, for a master."
        get? true
        multitenancy :bypass_all
        prepare set_context(%{shared: %{private: %{multitenancy: :bypass_all}}})
        validate {TenantContext, require_master: true}
      end
    end

    policies do
      policy AdminAction do
        authorize_if {AccessPermissions, permissions: @names}
      end

      policy [AdminAction, action_type([:read, :create, :update, :destroy])] do
        authorize_if Master
        authorize_if expr(site_id == ^actor(:site_id))
      end

      policy [AdminAction, action_type(:action)] do
        authorize_if Master
        authorize_if OwnStore
      end
    end

    relationships do
      belongs_to :site, MishkaCmsCore.Runtime.Site do
        domain MishkaCmsCore.Runtime
        allow_nil? false
      end
    end
  end
end
