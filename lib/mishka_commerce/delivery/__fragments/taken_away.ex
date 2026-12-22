# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Fragments.TakenAway do
  @moduledoc """
  For what a person deletes and may want back: `:remove` keeps the row with the time it went (`removed_at`), and
  `:restore` brings it back as it was. The lists leave it out. One that is deleted is changed by nothing else.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext

  @gone dgettext_noop("errors", "This was deleted meanwhile. Look at the page again.")

  actions do
    for {name, master?} <- [list: false, master_list: true] do
      read name do
        description "Without the deleted ones."
        filter expr(is_nil(removed_at))
        multitenancy if(master?, do: :bypass_all, else: :enforce)
        pagination offset?: true, keyset?: true, required?: false, countable: true
        validate {TenantContext, require_master: master?}
      end
    end

    update :remove do
      description "Deletes it. `:restore` brings it back."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change set_attribute(:removed_at, &DateTime.utc_now/0)
    end

    update :restore do
      description "Brings a deleted one back as it was."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change set_attribute(:removed_at, nil)
    end
  end

  attributes do
    attribute :removed_at, :utc_datetime_usec, writable?: false
  end

  validations do
    validate attribute_equals(:removed_at, nil),
      on: [:update],
      where: negate(action_is([:remove, :restore])),
      message: @gone
  end
end
