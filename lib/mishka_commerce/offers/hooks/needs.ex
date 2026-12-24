# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Hooks.Needs do
  @moduledoc "That someone tries many discount codes, until the person reads their notification of it (`MishkaCommerce.Offers.Guesses`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.Need,
    key: "codes_tried",
    label: gettext_noop("Codes that are tried"),
    summary: gettext_noop("Says when someone tries many discount codes."),
    permissions: ["admin:dashboard:commerce:discount"]

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Offers.Guesses

  @impl true
  def lines(user) do
    case Guesses.waiting(user) do
      nil ->
        []

      at ->
        [
          %{
            id: "guesses",
            title: gettext("Someone is trying many discount codes"),
            detail: "#{Localized.date(at)} · #{gettext("Buyers can still use theirs.")}",
            icon: "tag",
            tone: :warn,
            priority: 35,
            link: "/admin/dashboard/commerce/discounts"
          }
        ]
    end
  end
end
