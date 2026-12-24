# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Hooks.Seo do
  @moduledoc """
  The head of the cart, the checkout and the thanks, on `runtime:page:seo`: the title in the language of the page, no search engine and no picture for
  who shares it.
  """

  use MishkaInstaller.Event.Hook, event: "runtime:page:seo", initial: %{priority: 62}

  alias MishkaCommerce.Mail.Hooks.Page.Seo
  alias MishkaCommerce.Storefront.Pages

  @impl true
  def call(%{record: record} = seo) do
    if record in Pages.own(),
      do: {:reply, :halt, Seo.private(seo)},
      else: {:reply, seo}
  end

  def call(seo), do: {:reply, seo}
end
