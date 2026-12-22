# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Fragments.Kept do
  @moduledoc """
  What every table of the delivery has: the repo, its id and times, the store's read, and the news of a change on the
  topic `shipping`, which carries the ids alone.
  """

  use Spark.Dsl.Fragment,
    of: Ash.Resource,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    notifiers: [Ash.Notifier.PubSub]

  alias MishkaCommerce.Buyers.Helpers

  postgres do
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end
  end

  actions do
    read :read do
      description "The store's rows, the deleted ones too."
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["area", "shipping", "created"], transform: &Helpers.only_ids/1
    publish_all :update, ["area", "shipping", "changed"], transform: &Helpers.only_ids/1
  end

  attributes do
    uuid_v7_primary_key :id
    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end
end
