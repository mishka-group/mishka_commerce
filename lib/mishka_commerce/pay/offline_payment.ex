# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

# The kind is newer than mishka_pay 0.0.4, where Commerce has no way to pay by hand.
if :offline_payment in MishkaPay.Ash.Resource.Kinds.kinds() do
  defmodule MishkaCommerce.Pay.OfflinePayment do
    @moduledoc """
    The store's own book of payments a person settles: cash on delivery, a bank transfer, paid at pickup. The
    `:offline_payment` kind of `MishkaPay.Ash.Resource`, which `MishkaPay.Providers.Offline` keeps its payments
    and each movement of money in, one at a time under a row lock.

    Nothing calls it but that provider, so no person holds an action that writes. A payment is shown and
    settled as a `MishkaCommerce.Pay.Payment`, like one of any provider.
    """

    use Ash.Resource,
      otp_app: :mishka_commerce,
      domain: MishkaCommerce,
      data_layer: AshPostgres.DataLayer,
      extensions: [MishkaPay.Ash.Resource],
      fragments: [MishkaCommerce.Resources.Fragments.PaymentPolicies]

    alias MishkaCommerce.Pay.Tenant

    postgres do
      table "mishka_commerce_offline_payments"
      repo Application.compile_env!(:mishka_cms_core, :repo)

      references do
        reference :site, on_delete: :delete
      end
    end

    mishka_pay do
      kind :offline_payment
    end

    actions do
      read :read do
        description "The payments of the store that a person settles."
        primary? true
        pagination offset?: true, keyset?: true, required?: false
      end
    end

    policies do
      policy action([:open, :write]) do
        forbid_if always()
      end
    end

    multitenancy do
      parse_attribute {Tenant, :site_id, []}
    end

    attributes do
      uuid_v7_primary_key :id
    end
  end
end
