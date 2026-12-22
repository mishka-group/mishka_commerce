# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Fragments.Offered do
  @moduledoc """
  For what a buyer may pick at the checkout: `:offer` and `:withhold` turn its `offered`, and change nothing else of it.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource

  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext

  actions do
    for {name, offered?} <- [offer: true, withhold: false] do
      update name do
        description "Offers it at the checkout, or not."
        require_atomic? false
        accept []
        validate {TenantContext, require_master: false}
        change set_attribute(:offered, offered?)
      end
    end
  end
end
