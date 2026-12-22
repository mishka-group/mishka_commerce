# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.KeptEdit do
  @moduledoc """
  What a person typed in the product editor and has not saved, kept while they type, so a closed laptop, a lost
  connection or a link pressed by mistake loses nothing.

  There is one for a person and a product, and one for the product they have not made yet (`product_id` is nothing).
  `params` are the fields of the form as it holds them, and `version` the product's when they began, so the page can say
  that somebody saved it since. It is written over on each change, and goes when the product is saved, or the person
  throws it away. One nobody came back to goes after thirty days.

  The product is one of the same store: its foreign key has the store in it.

  Nobody but its person reads it, a master included, and it is told on no topic.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshOban],
    fragments: [MishkaCommerce.Resources.Fragments.CataloguePolicies]

  alias AshOban.Checks.AshObanInteraction
  alias MishkaCmsCore.Accounts.User
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Catalogue.Product

  postgres do
    table "mishka_commerce_kept_edits"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
      reference :user, on_delete: :delete
      reference :product, on_delete: :delete, match_with: [site_id: :site_id]
    end
  end

  oban do
    triggers do
      trigger :forget do
        action :system_forget
        read_action :system_every
        use_tenant_from_record? true
        where expr(updated_at < ago(30, :day))
        scheduler_cron "50 3 * * *"
        queue :commerce
        max_attempts 5
        scheduler_module_name MishkaCommerce.Catalogue.KeptEdit.ForgetScheduler
        worker_module_name MishkaCommerce.Catalogue.KeptEdit.ForgetWorker
      end
    end
  end

  actions do
    read :read do
      description "What the person has not saved, of every product."
      primary? true
      pagination keyset?: true, required?: false
    end

    read :of_product do
      description "What the person has not saved of one product, or of the one they are making."
      argument :product_id, :uuid

      filter expr(
               product_id == ^arg(:product_id) or
                 (is_nil(product_id) and is_nil(^arg(:product_id)))
             )

      validate {TenantContext, require_master: false}
    end

    read :system_every do
      description "Those of every store, for the job."
      multitenancy :bypass_all
      pagination keyset?: true, required?: false
    end

    create :keep do
      description "Keeps what the person typed, over what was kept before."
      primary? true
      accept [:product_id, :params, :version]
      upsert? true
      upsert_identity :one_a_person
      upsert_fields [:params, :version, :updated_at]
      validate {TenantContext, require_master: false}
      change relate_actor(:user)
    end

    destroy :throw_away do
      description "Takes it away: the product was saved, or the person did not want it."
      primary? true
      validate {TenantContext, require_master: false}
    end

    destroy :system_forget do
      description "Takes away one nobody came back to."
    end
  end

  policies do
    bypass AshObanInteraction do
      authorize_if always()
    end

    policy action([:read, :of_product, :master_read, :master_get, :throw_away]) do
      authorize_if expr(user_id == ^actor(:id))
    end

    policy action([:system_every, :system_forget]) do
      forbid_if always()
    end
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :params, :map do
      allow_nil? false
      sensitive? true
      default %{}
      description "The fields of the form, by their names. No key and no password is among them."
    end

    attribute :version, :integer do
      description "The version of the product they began from."
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :user, User do
      domain MishkaCmsCore.Accounts
      allow_nil? false
    end

    belongs_to :product, Product do
      attribute_writable? true
    end
  end

  identities do
    identity :one_a_person, [:site_id, :user_id, :product_id], nils_distinct?: false
  end
end
