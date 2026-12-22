# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.Settings do
  @moduledoc "The shop's own rule, drawn with Commerce's in \"Rules of the store\"."

  use MishkaInstaller.Event.Hook, event: "settings:register", initial: %{priority: 60}
  use Gettext, backend: MishkaCmsCore.Gettext

  @impl true
  def call(%{definitions: definitions} = data) do
    gift_wrap =
      MishkaCommerce.Settings.define("commerce.my_shop.gift_wrap", :boolean,
        default: false,
        group: "orders",
        label: gettext_noop("Offer gift wrapping"),
        description: gettext_noop("A buyer can ask for it in the cart.")
      )

    {:reply, %{data | definitions: definitions ++ [gift_wrap]}}
  end
end
