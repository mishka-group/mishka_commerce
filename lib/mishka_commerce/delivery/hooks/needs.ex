# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Hooks.Needs do
  @moduledoc "What keeps a store that is open from sending a parcel at home (`MishkaCommerce.Delivery.ready/1`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.Need,
    key: "delivery_missing",
    label: gettext_noop("Delivery that is not set up"),
    summary: gettext_noop("Says when a store that sells has no price for a delivery at home."),
    permissions: ["admin:dashboard:commerce:delivery"]

  alias MishkaCommerce.Delivery

  @impl true
  def lines(%{site_id: nil}), do: []

  def lines(%{site_id: site_id}) do
    with %{state: :open} <-
           MishkaCommerce.public_store_profile!(tenant: site_id, authorize?: false),
         {:missing, _what} <- Delivery.ready(site_id) do
      [
        %{
          id: "home",
          title: gettext("No delivery at home has a price"),
          detail: gettext("Buyers cannot order what has to be sent."),
          icon: "truck",
          tone: :bad,
          priority: 25,
          link: "/admin/dashboard/commerce/shipping"
        }
      ]
    else
      _closed_or_ready -> []
    end
  end
end
