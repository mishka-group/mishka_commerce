# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Area do
  @moduledoc """
  The offers area: discounts, their codes and what they gave, with the pages Discounts and One discount.
  """

  @behaviour MishkaCommerce.Area

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.{Offers, Settings}

  @names ["admin:dashboard:commerce:discount"]

  @impl true
  def topics, do: ["discounts"]

  @impl true
  def samples, do: [Offers.Samples]

  @impl true
  def settings do
    [
      Settings.define(Offers.with_free_delivery_key(), :boolean,
        default: true,
        permission: ["admin:api:commerce:discount" | @names],
        label: gettext_noop("A code counts on top of free delivery"),
        description: gettext_noop("Off: a cart that gets free delivery takes no code.")
      )
    ]
  end
end
