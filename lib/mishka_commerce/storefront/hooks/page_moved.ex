# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Hooks.PageMoved do
  @moduledoc """
  Sends the old address of a product to the one it has now, with a 301, on `runtime:page:moved`: a slug it had before, in the
  language of the page. A product nobody may see has no new address, so its old one answers 404 as if it never was.
  """

  use MishkaInstaller.Event.Hook, event: "runtime:page:moved", initial: %{priority: 60}

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Storefront.Address

  @impl true
  def call(nil, %{
        record: "commerce:product",
        site_id: site_id,
        params: %{"slug" => slug} = params
      })
      when is_binary(site_id) and is_binary(slug) do
    language = params[Languages.capture()] || Languages.primary(site_id)

    with {:error, _not_its_slug} <-
           MishkaCommerce.public_product_text(language, slug, tenant: site_id),
         {:ok, %{slug: now}} <-
           MishkaCommerce.former_product_text(language, slug, tenant: site_id),
         to when is_binary(to) <-
           Address.plain(site_id, "commerce:product", language, %{"slug" => now}) do
      {:reply, {to, 301}}
    else
      _stays -> {:reply, nil}
    end
  end

  def call(answer, _meta), do: {:reply, answer}
end
