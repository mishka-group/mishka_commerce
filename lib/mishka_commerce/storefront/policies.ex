# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Policies do
  @moduledoc """
  The pages of rules a shop needs: refunds, privacy, the terms of sale and delivery, and what plugins bring
  (`MishkaCommerce.Plugin.PolicyPage`). Each is a page of the site at `/policies/<slug>`, found by what it says it shows
  (`"commerce:policy:<slug>"`), so a seller edits it as any page and may move it.

  Commerce never makes one live by itself: a person reads our text (`text/2`) and publishes it as it is (`publish_text/3`), or starts a
  draft of it (`start/3`), changes it and publishes that. The text is a first wording and no advice of a lawyer, and says so on the
  admin page. It names who sells from the details of the store, which are asked for before the text is published.

  A buyer has to find the ones of `needed/0` in most countries. `still_needed/1` says which an open shop has not.

  A state is `:missing`, `:draft` or `:live`, and who keeps the storefront sees it without a right to the CMS's own pages. A text of a
  plugin and the name of a store are written as text, never as markup of the page.
  """

  require Ash.Query

  alias MishkaCmsCore.Runtime.{Languages, Page, SiteLayout}
  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCommerce.{Failure, Plugins}
  alias MishkaCommerce.Plugin.PolicyPage
  alias MishkaCommerce.Store.Helpers.ShopLanguages
  alias MishkaCommerce.Store.StoreProfile
  alias MishkaCommerce.Storefront.{Address, Kit, Pages, Visitor, Words}

  @kind "commerce:policy:"
  @built_in [
    %{slug: "refunds", label: "Refunds and returns", links: ["footer", "checkout", "emails"]},
    %{slug: "privacy", label: "Privacy", links: ["footer", "checkout", "emails"]},
    %{slug: "terms", label: "Terms of sale", links: ["footer", "checkout"]},
    %{slug: "delivery", label: "Delivery", links: ["footer", "checkout"]}
  ]

  @doc "Every page of rules the store may have: `%{slug:, label:, links:, plugin:, brought_by:}`, the last the plugin's name for one of its own."
  @spec kinds(String.t()) :: [map()]
  def kinds(site_id) do
    own = Enum.map(@built_in, &Map.merge(&1, %{plugin: nil, brought_by: nil}))

    brought =
      for plugin <- Plugins.all(PolicyPage, site_id), info = plugin.info() do
        %{
          slug: info.slug,
          label: info.label,
          links: info.links,
          plugin: plugin,
          brought_by: info.label
        }
      end

    texts = Map.new(brought, &{&1.slug, &1.plugin})
    slugs = Enum.map(own, & &1.slug)

    Enum.map(own, &%{&1 | plugin: texts[&1.slug]}) ++ Enum.reject(brought, &(&1.slug in slugs))
  end

  @doc "The slugs a shop has to show in most countries, whatever it sells."
  @spec needed() :: [String.t()]
  def needed, do: Enum.map(@built_in, & &1.slug)

  @doc "The needed pages of `rows`, each with a slug as its `id`, that no visitor can read yet."
  @spec still_needed([struct()]) :: [struct()]
  def still_needed(rows), do: Enum.filter(rows, &(&1.id in needed() and &1.state != :live))

  @doc "The live pages of rules linked from `place`, in the first language they read that has one."
  @spec links(Visitor.t(), String.t()) :: [%{title: String.t(), href: String.t()}]
  def links(%Visitor{site_id: site_id} = visitor, place) do
    for %{slug: slug, label: label, links: links} <- kinds(site_id),
        place in links,
        href = linked(visitor, slug),
        do: %{title: Words.said(label), href: href}
  end

  defp linked(%{site_id: site_id, reads: languages}, slug) do
    Enum.find_value(languages, fn language ->
      Address.plain(site_id, @kind <> slug, language, %{})
    end)
  end

  @doc "Where the page of a kind of `all/1` is, or will be, in `language`."
  @spec address(String.t(), map(), String.t()) :: String.t() | nil
  def address(site_id, %{page: %{path: path}}, language),
    do: Address.filled(path, language, %{}, site_id)

  def address(site_id, %{slug: slug}, language),
    do: Address.filled(path(slug), language, %{}, site_id)

  defp path(slug), do: "/:#{Languages.capture()}/policies/#{slug}"

  @doc "The page of a slug as the admin sees it: `{state, page}`, the page nil while it is missing."
  @spec state(String.t(), String.t()) :: {:missing | :draft | :live, struct() | nil}
  def state(site_id, slug), do: site_id |> pages() |> state_of(slug)

  @doc "Every page of rules, each of `kinds/1` with its `state` and its `page`."
  @spec all(String.t()) :: [map()]
  def all(site_id) do
    pages = pages(site_id)

    for kind <- kinds(site_id) do
      {state, page} = state_of(pages, kind.slug)
      Map.merge(kind, %{state: state, page: page})
    end
  end

  defp state_of(pages, slug) do
    case Enum.find(pages, &(&1.extra["record"] == @kind <> slug)) do
      nil -> {:missing, nil}
      %{active: true} = page -> {:live, page}
      page -> {:draft, page}
    end
  end

  defp pages(site_id) do
    Page
    |> Ash.Query.for_read(:read_any, %{}, authorize?: false)
    |> Ash.Query.filter(
      site_id == ^site_id and fragment("?->>'record' LIKE 'commerce:policy:%'", extra)
    )
    |> Ash.Query.select([
      :id,
      :site_id,
      :name,
      :title,
      :path,
      :language,
      :active,
      :extra,
      :updated_at
    ])
    |> Ash.Query.sort(inserted_at: :asc)
    |> Ash.read!(authorize?: false)
  end

  @doc """
  Writes the draft of a page of rules, as `actor`, who keeps the storefront: at `/policies/<slug>` in the main language
  of the shop. `{:error, :there}` when it is there already.
  """
  @spec start(map(), String.t(), String.t()) :: {:ok, struct()} | {:error, term()}
  def start(actor, site_id, slug) do
    with %{} = kind <- Enum.find(kinds(site_id), {:error, :unknown}, &(&1.slug == slug)),
         {:missing, nil} <- state(site_id, slug) do
      %{language: language} = store = store(site_id)

      Pages.write(actor, site_id, %{
        name: "Policy #{slug}",
        title: title(kind, language),
        path: path(slug),
        language: language,
        format: :heex,
        section: "commerce",
        template: template(kind, store),
        extra: %{"record" => @kind <> slug},
        layout_id: SiteLayout.layout_id(site_id),
        active: false
      })
    else
      {:error, reason} -> {:error, reason}
      {_draft_or_live, _page} -> {:error, :there}
    end
  end

  defp title(%{label: label}, language),
    do: Kit.nearest(Kit.words()[label] || %{}, language) || label

  @doc """
  The text a page of rules starts with, for a person to read before it is published: `%{title:, language:, parts:, lacks:}`, the
  last the details of the store it has no words for, `:legal_name` and `:address`.
  """
  @spec text(String.t(), String.t()) :: {:ok, map()} | {:error, :unknown}
  def text(site_id, slug) do
    with %{} = kind <- Enum.find(kinds(site_id), {:error, :unknown}, &(&1.slug == slug)) do
      %{language: language} = store = store(site_id)
      lacks = if slug == "terms", do: store.lacks, else: []
      title = title(kind, language)
      {:ok, %{title: title, language: language, parts: parts(kind, store), lacks: lacks}}
    end
  end

  @doc "Publishes the text of `text/2` as it is, as `actor`, who read it. `{:error, :lacks}` while the store has to say who sells."
  @spec publish_text(map(), String.t(), String.t()) :: {:ok, struct()} | {:error, term()}
  def publish_text(actor, site_id, slug) do
    with {:ok, %{lacks: []}} <- text(site_id, slug),
         {:ok, page} <- start(actor, site_id, slug) do
      publish(actor, page)
    else
      {:ok, _lacking} -> {:error, :lacks}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc "Shows a page of rules to visitors, as `actor`, who keeps the storefront."
  @spec publish(map(), struct()) :: {:ok, struct()} | {:error, term()}
  def publish(actor, %Page{} = page), do: Pages.show(actor, page, true)

  defp store(site_id) do
    details = Ash.read_one!(StoreProfile, tenant: site_id, authorize?: false) || %{}
    seller = for key <- [:legal_name, :address, :phone], do: details |> Map.get(key) |> filled()

    %{
      name: store_name(site_id),
      language: site_id |> ShopLanguages.shown() |> hd(),
      email: nil,
      seller: seller |> Enum.reject(&is_nil/1) |> Enum.join("\n"),
      lacks: for(key <- [:legal_name, :address], is_nil(filled(Map.get(details, key))), do: key)
    }
  end

  defp filled(text) when is_binary(text), do: if(String.trim(text) != "", do: text)
  defp filled(_nothing), do: nil

  defp store_name(site_id) do
    case SiteState.get(site_id) do
      {:ok, %{name: name}} -> name
      _none -> ""
    end
  end

  defp template(kind, store) do
    """
    <article class="mx-auto flex max-w-[68ch] flex-col gap-8 py-12 text-fg dark:text-fg-dark" data-role="commerce-policy">
      <h1 class="text-3xl font-bold leading-tight">{@page.title}</h1>
    #{kind |> parts(store) |> Enum.map_join("\n", &section/1)}
    </article>
    """
  end

  defp parts(%{plugin: nil, slug: slug}, store), do: Kit.policy(slug, store)

  defp parts(%{plugin: plugin}, store) do
    case Failure.guarded(plugin, :text, [store]) do
      {:ok, [_ | _] = parts} -> parts
      _failed -> []
    end
  end

  defp section(%{title: title, text: text}) do
    paragraphs =
      text
      |> String.split(~r/\R{2,}/, trim: true)
      |> Enum.map_join("\n", &~s(    <p class="whitespace-pre-line leading-7">#{plain(&1)}</p>))

    """
      <section class="flex flex-col gap-3">
        <h2 class="text-xl font-semibold">#{plain(title)}</h2>
    #{paragraphs}
      </section>\
    """
  end

  defp plain(text) do
    text
    |> Phoenix.HTML.html_escape()
    |> Phoenix.HTML.safe_to_string()
    |> String.replace("{", "&lbrace;")
    |> String.replace("}", "&rbrace;")
  end
end
