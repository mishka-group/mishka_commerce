# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Hooks.Page.Seo do
  @moduledoc """
  The head of a page behind a link of an email, on `runtime:page:seo`: its title in the language of the page, no search engine, and no
  picture made for whoever shares it.
  """

  use MishkaInstaller.Event.Hook, event: "runtime:page:seo", initial: %{priority: 61}

  alias MishkaCmsCore.Runtime.Seo
  alias MishkaCommerce.Mail.LinkPages
  alias MishkaCommerce.Storefront.{Pages, Words}

  @impl true
  def call(%{record: record} = seo) do
    if LinkPages.kind(record),
      do: {:reply, :halt, private(seo)},
      else: {:reply, seo}
  end

  def call(seo), do: {:reply, seo}

  @doc "`seo` for a page that is one person's alone: its title in the language of the page, and in no search engine."
  @spec private(map()) :: map()
  def private(%{title: title} = seo) do
    title = if title in Pages.first_words(), do: Words.said(title), else: title
    robots = Seo.stored_tag("meta", %{"name" => "robots"}, "noindex, nofollow")
    %{seo | title: title, tags: [robots], card: false}
  end
end
