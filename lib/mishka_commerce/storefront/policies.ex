# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Policies do
  @moduledoc """
  The pages of rules a shop needs: refunds, privacy, the terms of sale and delivery, and what plugins bring
  (`MishkaCommerce.Plugin.PolicyPage`). Each is a page of the site at `/policies/<slug>`, found by what it says it shows
  (`"commerce:policy:<slug>"`), so a seller edits it as any page and may move it.

  Commerce never makes one live by itself: a person reads our text (`text/4`) and publishes it as it is (`publish_text/4`), or starts a
  draft of it (`start/4`), changes it and publishes that. The text is a first wording and no advice of a lawyer, and says so on the
  admin page. It is written in English and translated in the catalogue of the site (`MishkaCommerce.Storefront.PolicyTexts`).

  A page that says who sells takes it from the settings of the store, read as the actor: who may not open those gets no page with them
  and publishes none, and a plugin is handed them only for a page that declares it says so (`seller: true`).

  A buyer has to find the ones of `needed/0` in most countries. `still_needed/1` says which an open shop has not.

  A state is `:missing`, `:draft` or `:live`, and who keeps the storefront sees it without a right to the CMS's own pages. A text of a
  plugin and the name of a store are written as text, never as markup of the page.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Runtime.{Languages, Page, SiteLayout}
  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCommerce.{Failure, Plugins}
  alias MishkaCommerce.Plugin.PolicyPage
  alias MishkaCommerce.Store.Helpers.ShopLanguages
  alias MishkaCommerce.Store.StoreProfile
  alias MishkaCommerce.Storefront.{Address, Keeper, Pages, PolicyTexts, Visitor, Words}

  @kind "commerce:policy:"
  @built_in [
    %{slug: "refunds", label: "Refunds and returns", links: ["footer", "checkout", "emails"]},
    %{slug: "privacy", label: "Privacy", links: ["footer", "checkout", "emails"]},
    %{slug: "terms", label: "Terms of sale", links: ["footer", "checkout"]},
    %{slug: "delivery", label: "Delivery", links: ["footer", "checkout"]}
  ]

  @doc "Every page of rules the store may have: `%{slug:, label:, links:, seller:, plugin:, brought_by:}`, `seller` whether it says who sells and the last the plugin's name for one of its own."
  @spec kinds(String.t()) :: [map()]
  def kinds(site_id) do
    own =
      Enum.map(
        @built_in,
        &Map.merge(&1, %{plugin: nil, brought_by: nil, seller: &1.slug == "terms"})
      )

    brought =
      for plugin <- Plugins.all(PolicyPage, site_id), info = plugin.info() do
        %{
          slug: info.slug,
          label: info.label,
          links: info.links,
          seller: info.seller,
          plugin: plugin,
          brought_by: info.label
        }
      end

    texts = Map.new(brought, &{&1.slug, Map.take(&1, [:plugin, :seller])})
    slugs = Enum.map(own, & &1.slug)

    Enum.map(own, &Map.merge(&1, texts[&1.slug] || %{})) ++
      Enum.reject(brought, &(&1.slug in slugs))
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
  of the shop. `{:error, :there}` when it is there already, and `:hidden` or `:lacks` as `publish_text/4` says.
  """
  @spec start(map(), String.t(), String.t(), keyword()) :: {:ok, struct()} | {:error, term()}
  def start(actor, site_id, slug, opts \\ []) do
    with {:ok, text} <- text(actor, site_id, slug, opts),
         :ok <- complete(text),
         {:missing, nil} <- state(site_id, slug) do
      Pages.write(actor, site_id, %{
        name: "Policy #{slug}",
        title: text.title,
        path: path(slug),
        language: text.language,
        format: :heex,
        section: "commerce",
        template: template(text.parts),
        extra: %{"record" => @kind <> slug},
        layout_id: SiteLayout.layout_id(site_id),
        active: false
      })
    else
      {:error, reason} -> {:error, reason}
      {_draft_or_live, _page} -> {:error, :there}
    end
  end

  defp complete(%{seller: seller}) when seller in [:hidden, :lacks], do: {:error, seller}
  defp complete(_text), do: :ok

  @doc """
  The text a page of rules starts with, for `actor` to read before it is published: `%{title:, language:, parts:, english?:, seller:, phone?:}`.

  It is in the language of the shop, and `english?` is true where ours is in English instead, since the catalogue of the site has no
  translation of it. A plugin answers for the language of its own.

  `seller` is how it says who sells: `:none` when the page does not, `:told`, `:lacks` while the legal name or the address is not
  filled in, and `:hidden` for an actor who may not read the settings of the store. A line that says so stands in place of the
  details in the last two. `phone?` is whether there is a phone to add, which only `phone: true` puts in.
  """
  @spec text(map(), String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def text(actor, site_id, slug, opts \\ []) do
    with :ok <- Keeper.check(actor, site_id),
         %{} = kind <- Enum.find(kinds(site_id), {:error, :unknown}, &(&1.slug == slug)) do
      language = site_id |> ShopLanguages.shown() |> hd()
      store = %{name: store_name(site_id), language: language, email: nil}

      {seller, words, phone?} =
        if kind.seller, do: seller(actor, site_id, opts), else: {:none, nil, false}

      {parts, english?} =
        parts(kind, if(words, do: Map.put(store, :seller, words), else: store))

      {:ok,
       %{
         title: PolicyTexts.title(kind.label, language),
         language: language,
         parts: parts,
         english?: english?,
         seller: seller,
         phone?: phone?
       }}
    end
  end

  @doc """
  Publishes the text of `text/4` as it is, as `actor`, who read it. `{:error, :lacks}` while the store has to say who sells, and
  `{:error, :hidden}` for who may not read that.
  """
  @spec publish_text(map(), String.t(), String.t(), keyword()) ::
          {:ok, struct()} | {:error, term()}
  def publish_text(actor, site_id, slug, opts \\ []) do
    with {:ok, page} <- start(actor, site_id, slug, opts), do: publish(actor, page)
  end

  @doc """
  Shows a page of rules to visitors, as `actor`, who keeps the storefront. `{:error, :hidden}` for one that says who sells, while the
  actor may not read the settings that says it.
  """
  @spec publish(map(), struct()) :: {:ok, struct()} | {:error, term()}
  def publish(actor, %Page{site_id: site_id, extra: %{"record" => @kind <> slug}} = page) do
    with :ok <- Keeper.check(actor, site_id),
         :ok <- may_tell(actor, site_id, slug),
         do: Pages.show(actor, page, true)
  end

  defp may_tell(actor, site_id, slug) do
    kind = Enum.find(kinds(site_id), &(&1.slug == slug))

    if kind && kind.seller && details(actor, site_id) == :hidden,
      do: {:error, :hidden},
      else: :ok
  end

  defp seller(actor, site_id, opts) do
    case details(actor, site_id) do
      :hidden ->
        {:hidden,
         gettext(
           "The seller's name and address come from the store's settings. Ask somebody who may open them to publish this page."
         ), false}

      %{legal_name: name, address: address} when is_nil(name) or is_nil(address) ->
        {:lacks,
         gettext(
           "The legal name and the address of the store stand here once they are filled in."
         ), false}

      %{legal_name: name, address: address, phone: phone} ->
        added = if opts[:phone] == true and phone, do: [phone], else: []
        {:told, Enum.join([name, address | added], "\n"), phone != nil}
    end
  end

  defp details(actor, site_id) do
    StoreProfile
    |> Ash.Query.for_read(:current, %{}, actor: actor, tenant: site_id)
    |> Ash.read_one()
    |> case do
      {:ok, %{legal_name: %Ash.ForbiddenField{}}} -> :hidden
      {:ok, %{} = profile} -> Map.new([:legal_name, :address, :phone], &{&1, filled(profile, &1)})
      _not_theirs -> :hidden
    end
  end

  defp filled(profile, key) do
    case Map.get(profile, key) do
      text when is_binary(text) -> if String.trim(text) != "", do: text
      _none -> nil
    end
  end

  defp store_name(site_id) do
    case SiteState.get(site_id) do
      {:ok, %{name: name}} -> name
      _none -> ""
    end
  end

  defp template(parts) do
    """
    <article class="mx-auto flex max-w-[68ch] flex-col gap-8 py-12 text-fg dark:text-fg-dark" data-role="commerce-policy">
      <h1 class="text-3xl font-bold leading-tight">{@page.title}</h1>
    #{Enum.map_join(parts, "\n", &section/1)}
    </article>
    """
  end

  defp parts(%{plugin: nil, slug: slug}, %{language: language} = store),
    do: PolicyTexts.said(slug, language, %{name: store.name, seller: store[:seller]})

  defp parts(%{plugin: plugin}, %{language: language} = store) do
    case Languages.speaking(language, fn -> Failure.guarded(plugin, :text, [store]) end) do
      {:ok, [_ | _] = parts} -> {parts, false}
      _failed -> {[], false}
    end
  end

  defp section(%{title: title, text: text}) do
    paragraphs =
      text
      |> String.split(~r/\R{2,}/, trim: true)
      |> Enum.map_join(
        "\n",
        &~s(    <p class="whitespace-pre-line leading-7" dir="auto">#{plain(&1)}</p>)
      )

    """
      <section class="flex flex-col gap-3">
        <h2 class="text-xl font-semibold" dir="auto">#{plain(title)}</h2>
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
