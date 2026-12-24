# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Hooks.Needs do
  @moduledoc "The money that came and no order has, or that an order lost: the list \"Needs you\" of the page Payments."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.Need,
    key: "payments_waiting",
    label: gettext_noop("Payments that wait"),
    summary: gettext_noop("Money that came and no order has, or that an order lost."),
    permissions: ["admin:dashboard:commerce:payment"]

  require Ash.Query

  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Pay.Payment

  @impl true
  def lines(%{site_id: site_id} = user) do
    [
      %{
        id: "money",
        title: gettext("A payment has no order"),
        count: count(site_id, user),
        detail: gettext("Accept it or give it back."),
        icon: "card",
        tone: :bad,
        priority: 15,
        link: "/admin/dashboard/commerce/payments"
      }
    ]
  end

  defp count(site_id, user) do
    waits = Payment |> Ash.Query.for_read(:needs_you, %{}, Reader.opts(user))

    if site_id,
      do: Ash.count!(waits),
      else:
        Payment
        |> Ash.Query.for_read(:master_read, %{}, Reader.opts(user))
        |> Ash.Query.filter(^waits.filter)
        |> Ash.count!()
  end
end
