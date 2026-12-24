# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Storefront.Index do
  @moduledoc """
  What a visitor sees of one store, `/admin/dashboard/commerce/storefront`: the pages of its shop, what the checkout asks, what search
  engines are told, the pages of rules, the search and its filters, the blocks for the page builder, the product feeds, the tags of
  other companies, and how a product looks.

  The pages themselves are pages of the site, changed in the page builder. Who keeps the storefront may show, stop and publish them
  here (`MishkaCommerce.Storefront.Keeper`). A master on All stores picks the store first.

  Who may set a store up finds the newer blocks and pages of an update of Commerce here, in the core's own window
  (`MishkaCmsCoreWeb.Live.Admin.Components.ExtensionInstallerPanel`): a block somebody edited is written over only when asked, and a
  newer page is a draft beside the one that is live.

  A plugin joins with a page of rules (`MishkaCommerce.Plugin.PolicyPage`), a search (`MishkaCommerce.Plugin.SearchSource`), a block
  (`MishkaCommerce.Plugin.Block`), a feed (`MishkaCommerce.Plugin.Feed`) or a tag (`MishkaCommerce.Plugin.Tag`). One turned on or off
  shows at once.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.storefront")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Authoring.Section
  alias MishkaCmsCore.Runtime.{Languages, Seo}
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, Windows}
  alias MishkaCmsCoreWeb.Live.Admin.Components.{ExtensionInstallerPanel, KitUpgradePanel}
  alias MishkaCommerce.{Pay, Permissions, Plugins, Provision, Settings, Storefront, Topics}
  alias MishkaCommerce.Plugin.{SearchSource, Tag}
  alias MishkaCommerce.Store.Helpers.ShopLanguages
  alias MishkaCommerce.Store.IoRequest

  alias MishkaCommerce.Storefront.{
    Address,
    Area,
    BlockRow,
    Blocks,
    Feeds,
    Filters,
    Keeper,
    Pages,
    PagesExport,
    Policies,
    PolicyRow,
    SearchRules,
    ShopPage,
    Tally,
    Terms
  }

  alias MishkaCommerce.Mail.LinkPages
  alias MishkaCommerce.Storefront.Changes.SaveSearchRules
  alias MishkaCommerceWeb.{Components, Design, ShopPagesExportController, UIAdapter}
  alias MishkaCommerceWeb.Parts.Storefront.{FeedCard, Looks, PageRow}

  alias MishkaCommerceWeb.Shared.{
    FormWindow,
    IoButton,
    IoForm,
    Refusal,
    StoreName,
    StorePick,
    StoreSwitch
  }

  alias MishkaGervaz.Messages
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Toast

  @path "/admin/dashboard/commerce/storefront"
  @search "commerce-storefront-search"
  @block "commerce-storefront-block"
  @policy "commerce-storefront-policy"
  @blocks "commerce-storefront-blocks"
  @checkout Enum.map(~w(guest phone note terms newsletter), &("commerce.checkout." <> &1))
  @engines Enum.map(~w(rich_data sitemap share_picture), &("commerce.storefront." <> &1))
  @card "commerce.storefront.card"
  @photo "commerce.storefront.photo"
  @needed ["commerce:cart", "commerce:checkout", "commerce:thanks"]
  @behind_links LinkPages.records()
  @drawn 5

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    if connected?(socket) do
      Topics.subscribe(["plugins"], user.site_id)
      Phoenix.PubSub.subscribe(MishkaCmsCore.PubSub, Languages.topic())
    end

    new_socket =
      socket
      |> assign(
        page_title: gettext("Storefront"),
        site_id: user.site_id,
        site_name: StoreName.of(user.site_id),
        rules: StoreSwitch.rules(Area),
        language: nil,
        block: nil,
        download: nil,
        numbers: nil,
        builder?: Section.allowed?(user, :page),
        checkout: @checkout,
        engines: @engines,
        windows: %{search: @search, block: @block, rules: @policy},
        policy: nil,
        blocks_id: @blocks
      )
      |> newer()
      |> read()
      |> count()
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()

    {:ok, new_socket}
  end

  defp newer(%{assigns: %{site_id: site_id, current_user: actor}} = socket) do
    socket
    |> assign(:may_provision?, site_id != nil and Provision.allowed?(actor, site_id))
    |> ExtensionInstallerPanel.setup(
      app: :mishka_commerce,
      noun: gettext("shop"),
      manifest: Provision.manifest()
    )
    |> ExtensionInstallerPanel.start_on(site_id)
    |> KitUpgradePanel.setup(
      kit: "mishka_commerce",
      app: "mishka_commerce",
      noun: gettext("blocks of the shop"),
      pages: &Provision.sample_pages/2,
      draft_label: gettext("Page of the shop")
    )
  end

  defp read(%{assigns: %{site_id: nil}} = socket), do: assign(socket, :store?, false)

  defp read(%{assigns: %{site_id: site_id, current_user: actor}} = socket) do
    case MishkaCommerce.public_store_profile(tenant: site_id, not_found_error?: false) do
      {:ok, %{currency: _currency}} ->
        languages = ShopLanguages.shown(site_id)
        chosen = socket.assigns.language
        language = if chosen in languages, do: chosen, else: hd(languages)

        assign(socket,
          store?: true,
          languages: languages,
          language: language,
          pages: Pages.rows(site_id, language),
          incomplete: Pages.incomplete(site_id),
          policies: PolicyRow.of(site_id, language, actor),
          open?: Storefront.open?(site_id),
          blocks: BlockRow.of(site_id),
          feeds: Feeds.all(site_id),
          tags: Plugins.infos(Tag, site_id),
          searches: Plugins.infos(SearchSource, site_id),
          search: SaveSearchRules.now(site_id),
          options: Filters.choices(site_id),
          fields: Filters.fields(site_id),
          filters: Filters.offered(site_id),
          look: Storefront.look(site_id),
          on: Map.new(@checkout ++ @engines, &{&1, Settings.get(&1, site_id)}),
          sitemap: Seo.absolute("/sitemap.xml", Address.base(site_id)),
          shop: shop(site_id, language)
        )

      _no_store ->
        assign(socket, :store?, false)
    end
  end

  defp shop(site_id, language) do
    with address when is_binary(address) <- Address.plain(site_id, "commerce:shop", language, %{}),
         do: Seo.absolute(address, Address.base(site_id))
  end

  defp count(%{assigns: %{store?: false}} = socket), do: socket

  defp count(%{assigns: %{site_id: site_id}} = socket),
    do: Messages.start_async(socket, :numbers, fn -> numbers(site_id) end)

  defp numbers(site_id) do
    site_id
    |> Tally.numbers()
    |> Map.merge(%{
      products: Storefront.on_sale(site_id),
      items: Storefront.few(site_id, %{}, :newest, @drawn),
      ways: length(Pay.ways(site_id))
    })
  end

  @impl true
  def handle_async(:numbers, {:ok, numbers}, socket),
    do: {:noreply, assign(socket, :numbers, numbers)}

  def handle_async(:numbers, {:exit, _reason}, socket), do: {:noreply, socket}

  @impl true
  def handle_event("language", %{"option" => language}, socket) do
    new_socket =
      if language in socket.assigns.languages,
        do: socket |> assign(:language, language) |> read(),
        else: socket

    {:noreply, new_socket}
  end

  def handle_event("setting", %{"key" => key}, socket) when key in @checkout or key in @engines,
    do: {:noreply, flip(socket, key)}

  def handle_event("card", %{"option" => card}, socket),
    do:
      {:noreply,
       look(socket, @card, card, gettext("Product cards look different on every page now."))}

  def handle_event("photo", %{"option" => photo}, socket) do
    said = gettext("Photos are cut to the new shape. The files are not changed.")
    {:noreply, look(socket, @photo, photo, said)}
  end

  def handle_event("page_stop_now", %{"id" => record}, socket),
    do: {:noreply, show_page(socket, record, false)}

  def handle_event("policy_read", %{"id" => slug}, socket) when is_binary(slug) do
    new_socket =
      with {:ok, socket} <- read_policy(socket, slug, false),
           do: Windows.open(socket, @policy, :drawer)

    {:noreply, new_socket}
  end

  def handle_event("policy_publish_draft", %{"id" => slug}, socket),
    do: ask_policy(socket, slug)

  def handle_event("policy_phone", _params, %{assigns: %{policy: %{} = policy}} = socket) do
    new_socket =
      with {:ok, socket} <- read_policy(socket, policy.slug, not policy.phone), do: socket

    {:noreply, new_socket}
  end

  def handle_event("policy_publish_text", _params, %{assigns: %{policy: %{} = policy}} = socket) do
    %{site_id: site_id, current_user: actor} = socket.assigns

    new_socket =
      case Policies.publish_text(actor, site_id, policy.slug, phone: policy.phone) do
        {:ok, %{title: title}} ->
          said = gettext("{$page} is live. The shop links to it now.", page: title)
          socket |> Windows.close(@policy) |> refresh() |> Toast.push(:ok, said)

        {:error, reason} when reason in [:there, :unknown] ->
          socket |> Windows.close(@policy) |> refresh()

        {:error, error} ->
          refused(socket, error)
      end

    {:noreply, new_socket}
  end

  def handle_event("policy_draft", _params, %{assigns: %{policy: %{} = policy}} = socket),
    do: socket |> Windows.close(@policy) |> start_policy(policy.slug, phone: policy.phone)

  def handle_event(event, _params, socket)
      when event in ["policy_phone", "policy_publish_text", "policy_draft"],
      do: {:noreply, socket}

  def handle_event("policy_publish_now", %{"id" => slug}, socket) do
    new_socket =
      with_policy(socket, slug, fn %{name: name}, page, actor ->
        with {:ok, _page} <- Policies.publish(actor, page),
             do: {:ok, gettext("{$page} is live. The shop links to it now.", page: name), []}
      end)

    {:noreply, new_socket}
  end

  def handle_event("feed_switch", %{"key" => key}, socket),
    do: {:noreply, switch_feed(socket, key, undo?: true)}

  def handle_event("feed_build", %{"key" => key}, %{assigns: %{site_id: site_id}} = socket) do
    build = if Feeds.on?(site_id, key), do: &build_feed/3, else: &no_build/3
    {:noreply, with_feed(socket, key, &build.(socket, &1, &2))}
  end

  def handle_event("feed_copied", %{"key" => key}, %{assigns: %{site_id: site_id}} = socket) do
    said = gettext("Copied: {$address}", address: Feeds.address(site_id, key))
    {:noreply, Toast.push(socket, :info, said)}
  end

  def handle_event("kit_check", _params, %{assigns: %{site_id: site_id}} = socket),
    do: {:noreply, KitUpgradePanel.check(socket, site_id, socket.assigns.may_provision?)}

  def handle_event("kit_upgrade", %{"mode" => mode}, socket) do
    new_socket = KitUpgradePanel.upgrade(socket, mode, socket.assigns.may_provision?)
    {:noreply, refresh(new_socket)}
  end

  def handle_event("page_drafts", _params, socket),
    do: {:noreply, KitUpgradePanel.offer(socket, socket.assigns.may_provision?)}

  def handle_event("extension_install", _params, socket), do: {:noreply, repaired(socket)}

  def handle_event("pages_add", _params, socket), do: {:noreply, add_pages(socket)}

  def handle_event("page_draft", %{"record" => record}, socket) do
    %{site_id: site_id, current_user: actor, incomplete: incomplete} = socket.assigns

    new_socket =
      with true <- Enum.any?(incomplete, &(&1.record == record)),
           {:ok, _draft} <- Pages.draft(actor, site_id, record) do
        Toast.push(socket, :ok, Pages.draft_said())
      else
        false -> refresh(socket)
        {:error, error} -> refused(socket, error)
      end

    {:noreply, new_socket}
  end

  def handle_event("block_put", _params, socket) do
    %{site_id: site_id, current_user: actor} = socket.assigns

    new_socket =
      case Keeper.check(actor, site_id) do
        :ok ->
          Blocks.ensure!(site_id)

          socket
          |> Windows.close(@block)
          |> refresh()
          |> Toast.push(:ok, gettext("The block is in the page builder now."))

        {:error, error} ->
          refused(socket, error)
      end

    {:noreply, new_socket}
  end

  @impl true
  def handle_info({:store_picked, site_id}, socket),
    do: {:noreply, StorePick.keep(socket, site_id, @path)}

  def handle_info({:row_action, "page_show", %{"id" => record, "on" => on?}}, socket) do
    case Enum.find(socket.assigns.pages, &(&1.id == record)) do
      %{title: title} when (record in @needed or record in @behind_links) and on? != true ->
        question = [
          title: gettext("Stop showing {$page}?", page: title),
          body: without(record),
          tone: :danger,
          confirm_label: gettext("Stop showing it")
        ]

        {:noreply, Ask.ask(socket, question, nil, "page_stop_now", %{"id" => record})}

      _others ->
        {:noreply, show_page(socket, record, on? == true)}
    end
  end

  def handle_info({:row_action, "page_again", %{"id" => record}}, socket) do
    %{site_id: site_id, current_user: actor} = socket.assigns

    new_socket =
      case Pages.again(actor, site_id, record) do
        {:ok, %{title: title}} ->
          socket |> pages_back() |> Toast.push(:ok, shown_said(record, title, true))

        {:error, :there} ->
          refresh(socket)

        {:error, error} ->
          refused(socket, error)
      end

    {:noreply, new_socket}
  end

  def handle_info({:row_action, event, %{"id" => id}}, socket)
      when event in ["page_edit", "policy_edit"] do
    %{site_id: site_id, language: language, current_user: actor} = socket.assigns

    rows =
      if event == "page_edit",
        do: ShopPage.of(site_id, language, actor),
        else: PolicyRow.of(site_id, language, actor)

    case Enum.find(rows, &(&1.id == id)) do
      %{edit: edit} when is_binary(edit) -> {:noreply, push_navigate(socket, to: edit)}
      _gone -> {:noreply, refresh(socket)}
    end
  end

  def handle_info({:row_action, "policy_start", %{"id" => slug}}, socket),
    do: start_policy(socket, slug)

  def handle_info({:row_action, "policy_publish", %{"id" => slug}}, socket),
    do: ask_policy(socket, slug)

  def handle_info({:row_action, "block_open", %{"id" => name}}, socket) do
    new_socket =
      case Enum.find(socket.assigns.blocks, &(&1.id == name)) do
        nil -> refresh(socket)
        block -> socket |> assign(:block, block) |> Windows.open(@block, :drawer)
      end

    {:noreply, new_socket}
  end

  def handle_info({:form_saved, :create, %SearchRules{before: nil}}, socket) do
    said = gettext("Nothing changed in the search and the filters.")
    {:noreply, Toast.push(socket, :info, said)}
  end

  def handle_info({:form_saved, :create, %SearchRules{before: before}}, socket) do
    %{assigns: %{search: now, filters: filters}} = new_socket = read(socket)

    said =
      gettext(
        "The search looks at {$places}, a list has {$filters}, and {$groups} mean the same.",
        places: how_many_places(length(now.looks)),
        filters: how_many_filters(length(filters)),
        groups: how_many_groups(length(same(now)))
      )

    {:noreply, Toast.push(new_socket, :ok, said, undo: {:search, before})}
  end

  def handle_info({:form_saved, :create, %IoRequest{columns: columns}}, socket) do
    new_socket =
      socket
      |> assign(:download, ShopPagesExportController.path(socket.assigns.site_id, columns))
      |> Toast.push(:ok, gettext("The file is on its way to your downloads."))

    {:noreply, new_socket}
  end

  def handle_info({:toast_undo, {:setting, key}}, socket), do: {:noreply, flip(socket, key)}

  def handle_info({:toast_undo, {:page, record, shown?}}, socket),
    do: {:noreply, show_page(socket, record, shown?)}

  def handle_info({:toast_undo, {:feed, key}}, socket),
    do: {:noreply, switch_feed(socket, key, undo?: false)}

  def handle_info({:toast_undo, {:search, before}}, socket) do
    %{site_id: site_id, current_user: actor} = socket.assigns

    case SaveSearchRules.put(actor, site_id, before) do
      :ok -> {:noreply, read(socket)}
      {:error, error} -> {:noreply, refused(socket, error)}
    end
  end

  def handle_info({:commerce, "plugins", _moment, _about}, socket),
    do: {:noreply, refresh(socket)}

  def handle_info({:site_languages_changed, _site_id}, socket), do: {:noreply, refresh(socket)}
  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp flip(socket, key),
    do: StoreSwitch.flip(socket, key, Area, &read/1, undo: fn _on? -> {:setting, key} end)

  defp look(%{assigns: %{site_id: site_id, current_user: actor}} = socket, key, value, said) do
    if Settings.get(key, site_id) == value do
      socket
    else
      case Settings.put(actor, key, value, site_id) do
        {:ok, _saved} -> socket |> read() |> Toast.push(:ok, said)
        {:error, error} -> refused(socket, error)
      end
    end
  end

  defp repaired(%{assigns: %{may_provision?: allowed?}} = socket),
    do: installed(socket, allowed?, &(&1 |> pages_back() |> told_repair()))

  defp installed(%{assigns: %{site_id: site_id}} = socket, allowed?, then) do
    ran = ExtensionInstallerPanel.install(socket, site_id, allowed?)

    case ran.assigns.flash do
      %{"error" => why} -> ran |> clear_flash() |> refresh() |> Toast.push(:error, why)
      _went_well -> ran |> clear_flash() |> then.()
    end
  end

  defp told_repair(%{assigns: %{pages: pages, extension_install: %{message: message}}} = socket) do
    case gone(pages) do
      [] ->
        Toast.push(socket, :ok, message)

      gone ->
        said =
          gettext(
            "Somebody deleted these pages, so they stay away: {$pages}. To have them back, press Add the shop pages.",
            pages: named(gone)
          )

        Toast.push(socket, :warn, said)
    end
  end

  defp add_pages(%{assigns: %{may_provision?: true}} = socket),
    do: installed(socket, true, &(&1 |> refresh() |> add_deleted()))

  defp add_pages(socket), do: add_deleted(socket)

  defp add_deleted(%{assigns: %{site_id: site_id, current_user: actor}} = socket) do
    refused =
      Enum.find_value(gone(socket.assigns.pages), fn %{id: record} ->
        case Pages.again(actor, site_id, record) do
          {:error, error} when error != :there -> error
          _there_now -> nil
        end
      end)

    if refused,
      do: refused(refresh(socket), refused),
      else:
        socket
        |> pages_back()
        |> Toast.push(:ok, gettext("The pages are there. Buyers can see the shop."))
  end

  defp pages_back(%{assigns: %{site_id: site_id}} = socket) do
    Feeds.changed(site_id)
    refresh(socket)
  end

  defp gone(pages), do: Enum.filter(pages, &(&1.state == :missing))

  defp gone_title(gone, pages) when length(gone) == length(pages),
    do: gettext("Buyers cannot see the shop: its pages are missing.")

  defp gone_title(gone, _pages) do
    gettext("Buyers cannot see a part of the shop. Missing: {$pages}.",
      pages: named(gone)
    )
  end

  defp named(pages), do: pages |> Enum.map(& &1.title) |> Localized.list()

  defp show_page(%{assigns: %{site_id: site_id, current_user: actor}} = socket, record, shown?) do
    with %{page: %{title: title} = page} <- Enum.find(Pages.all(site_id), &(&1.record == record)),
         {:ok, _page} <- Pages.show(actor, page, shown?) do
      socket
      |> pages_back()
      |> Toast.push(
        if(shown? or record not in (@needed ++ @behind_links), do: :ok, else: :warn),
        shown_said(record, title, shown?),
        undo: {:page, record, not shown?}
      )
    else
      {:error, error} -> refused(socket, error)
      _gone -> refresh(socket)
    end
  end

  defp without("commerce:stop_link") do
    gettext(
      "It is where a buyer stops the emails. Emails that are not about an order are not sent until it is back."
    )
  end

  defp without(record) when record in @behind_links,
    do: gettext("Links in emails lead to this page. Without it they open the front of the shop.")

  defp without(_to_buy),
    do: gettext("Without this page nobody can buy. Do this only while you rebuild it.")

  defp shown_said(_record, title, true), do: gettext("{$page} is shown to visitors.", page: title)

  defp shown_said(record, title, _stopped) when record in @needed,
    do: gettext("{$page} is not shown any more. Nobody can buy until it is back.", page: title)

  defp shown_said(_record, title, _stopped),
    do: gettext("{$page} is not shown to visitors any more.", page: title)

  defp with_policy(%{assigns: %{site_id: site_id, current_user: actor}} = socket, slug, fun) do
    row = Enum.find(socket.assigns.policies, &(&1.id == slug))

    with %{} <- row,
         {:draft, page} <- Policies.state(site_id, slug),
         {:ok, said, opts} <- fun.(row, page, actor) do
      socket |> refresh() |> Toast.push(:ok, said, opts)
    else
      {:error, error} -> refused(socket, error)
      _not_a_draft -> refresh(socket)
    end
  end

  defp with_feed(%{assigns: %{feeds: feeds}} = socket, key, fun) do
    case Enum.find(feeds, fn {plugin, _feed} -> plugin.info().key == key end) do
      {plugin, feed} ->
        case fun.(feed, plugin.info().label) do
          {:error, error} -> refused(socket, error)
          %Phoenix.LiveView.Socket{} = new_socket -> new_socket
        end

      nil ->
        refresh(socket)
    end
  end

  defp build_feed(%{assigns: %{site_id: site_id, current_user: actor}} = socket, feed, name) do
    with {:ok, _feed} <- MishkaCommerce.build_feed_now(feed, tenant: site_id, actor: actor) do
      socket
      |> read()
      |> Toast.push(:ok, gettext("{$feed} is built again within a minute.", feed: name))
    end
  end

  defp no_build(socket, _feed, name) do
    said = gettext("{$feed} is off, so it is not built. Switch it on first.", feed: name)
    Toast.push(socket, :info, said)
  end

  defp switch_feed(socket, key, undo?: undo?) do
    opts = if undo?, do: [undo: {:feed, key}], else: []
    with_feed(socket, key, &switched(socket, key, &1, &2, opts))
  end

  defp switched(
         %{assigns: %{site_id: site_id, current_user: actor}} = socket,
         key,
         feed,
         name,
         opts
       ) do
    on? = not Feeds.on?(site_id, key)

    with {:ok, _off} <- Feeds.switch(actor, site_id, key, on?) do
      {tone, said} = feed_said(name, on?, feed.count)
      socket |> read() |> Toast.push(tone, said, opts)
    end
  end

  defp feed_said(name, false, _count),
    do: {:warn, gettext("{$feed} is off. A site that reads it gets \"not found\".", feed: name)}

  defp feed_said(name, true, count) do
    {:ok,
     gettext("{$feed} is on again, with {$products}.",
       feed: name,
       products: how_many_products(count)
     )}
  end

  defp refused(socket, :hidden) do
    said =
      gettext(
        "This page says who sells, which the settings of the store hold. Somebody who may open them has to make and publish it."
      )

    Toast.push(socket, :error, said)
  end

  defp refused(socket, :lacks) do
    said = gettext("Fill in the legal name and the address of the store first.")
    Toast.push(socket, :error, said)
  end

  defp refused(socket, error), do: Toast.push(socket, :error, Refusal.sentence(error))

  defp refresh(%{assigns: %{store?: false}} = socket), do: socket

  defp refresh(%{assigns: %{language: before}} = socket) do
    %{assigns: %{language: language} = assigns} = new_socket = read(socket)

    if assigns.store? and before == language do
      Table.touch(pages_id(language), Enum.map(assigns.pages, & &1.id))
      send_update(Table, id: policies_id(language), gervaz_refresh: true)
      send_update(Table, id: @blocks, gervaz_refresh: true)
    end

    new_socket
  end

  defp pages_id(language), do: "commerce-storefront-pages-" <> language
  defp policies_id(language), do: "commerce-storefront-policies-" <> language

  ## What the page says

  defp stats(assigns) do
    %{pages: pages, blocks: blocks, languages: languages, numbers: numbers} = assigns
    brought = Enum.count(blocks, & &1.plugin)

    [
      %{
        label: gettext("Pages of the shop"),
        value:
          gettext("{$count} of {$all}",
            count: Enum.count(pages, &(&1.state == :shown)),
            all: length(pages)
          ),
        note: gettext("shown to visitors"),
        icon: "doc",
        testid: "commerce-storefront-stat-pages"
      },
      %{
        label: gettext("Blocks"),
        value: Localized.number(length(blocks)),
        note: brought_said(brought),
        icon: "layout",
        tone: :ok,
        testid: "commerce-storefront-stat-blocks"
      },
      %{
        label: gettext("Languages"),
        value: Localized.number(length(languages)),
        note: Languages.names(languages),
        icon: "lang",
        tone: :mute,
        testid: "commerce-storefront-stat-languages"
      },
      %{
        label: gettext("Pages seen"),
        value: if(numbers, do: Localized.number(numbers.visits), else: "…"),
        note: gettext("in the last 30 days"),
        icon: "pulse",
        tone: :warn,
        testid: "commerce-storefront-stat-visits"
      }
    ]
  end

  defp brought_said(0), do: gettext("none added by a plugin")

  defp brought_said(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} added by a plugin}}\n* {{{$count} added by plugins}}",
      count: count
    )
  end

  defp said_of(%{store?: true} = assigns) do
    gettext(
      "The shop of {$store} is part of its site: {$pages} made by Commerce and {$blocks} for the page builder.",
      store: assigns.site_name,
      pages: how_many_pages(Enum.count(assigns.pages, &(&1.state == :shown))),
      blocks: how_many_blocks(length(assigns.blocks))
    )
  end

  defp said_of(_no_store), do: gettext("The pages, the search and the feeds of the shop.")

  defp steps(numbers, user) do
    [
      %{
        title: gettext("Address"),
        note: gettext("Guest or signed in"),
        path: page_of(user, :customer, "customers")
      },
      %{
        title: gettext("Delivery"),
        note: (numbers && how_many_zones(numbers.zones)) || "…",
        path: page_of(user, :delivery, "shipping")
      },
      %{
        title: gettext("Payment"),
        note: (numbers && how_many_ways(numbers.ways)) || "…",
        path: page_of(user, :payment, "payments")
      }
    ]
  end

  defp step_words(assigns) do
    ~H"""
    <span class="flex items-center gap-[7px] text-[10.5px] font-bold text-[#4f4bcc]">
      <span
        aria-hidden="true"
        class="flex size-[18px] flex-none items-center justify-center rounded-full bg-[#f2f1fc] text-[10px]"
      >
        {Localized.number(@place)}
      </span>
      {@step.title}
    </span>
    <span class="mt-[5px] block text-[11.5px] font-semibold text-[#3a382f]">{@step.note}</span>
    """
  end

  defp page_of(user, area, page),
    do: if(may?(user, area), do: "/admin/dashboard/commerce/" <> page)

  defp may?(user, area),
    do: MishkaCmsCore.Settings.permitted?(%{permission: Permissions.names(area)}, user)

  defp spoken(%{english?: true}), do: "en"
  defp spoken(%{language: language}), do: language

  defp read_policy(%{assigns: %{site_id: site_id, current_user: actor}} = socket, slug, phone?) do
    case Policies.text(actor, site_id, slug, phone: phone?) do
      {:ok, text} -> {:ok, assign(socket, :policy, Map.merge(text, %{slug: slug, phone: phone?}))}
      {:error, :unknown} -> refresh(socket)
      {:error, error} -> refused(socket, error)
    end
  end

  defp start_policy(socket, slug, opts \\ []) do
    %{site_id: site_id, current_user: actor} = socket.assigns

    new_socket =
      case Policies.start(actor, site_id, slug, opts) do
        {:ok, %{title: title}} ->
          said =
            gettext(
              "{$page} is made as a draft in the page builder, with a text to start with. Read it, make it yours, then publish it.",
              page: title
            )

          socket |> refresh() |> Toast.push(:ok, said)

        {:error, reason} when reason in [:there, :unknown] ->
          refresh(socket)

        {:error, error} ->
          refused(socket, error)
      end

    {:noreply, new_socket}
  end

  defp ask_policy(socket, slug) do
    case Enum.find(socket.assigns.policies, &(&1.id == slug)) do
      %{state: :draft} = row ->
        question = [
          title: gettext("Publish {$page}?", page: row.name),
          body:
            gettext("Visitors can read it at {$address}, and the shop links to it in: {$places}.",
              address: row.path,
              places: Localized.list(PageRow.links(row))
            ),
          confirm_label: gettext("Publish")
        ]

        {:noreply, Ask.ask(socket, question, nil, "policy_publish_now", %{"id" => slug})}

      _another ->
        {:noreply, refresh(socket)}
    end
  end

  defp needed_state(:draft), do: Design.pill(:warn, gettext("A draft"))
  defp needed_state(_missing), do: Design.pill(:bad, gettext("Missing"))

  defp not_linked(policies) do
    for %{state: state, links: links, name: name} <- policies,
        state != :live,
        "checkout" in links do
      if state == :draft,
        do: gettext("{$page} (a draft)", page: name),
        else: gettext("{$page} (missing)", page: name)
    end
  end

  defp engine_lines(assigns) do
    addresses = assigns.numbers && assigns.numbers.products * length(assigns.languages)

    [
      {gettext("Sitemap"), assigns.sitemap},
      {gettext("Product addresses"), (addresses && Localized.number(addresses)) || "…"},
      {gettext("Titles"), gettext("From the product, changed on its page")}
    ]
  end

  defp looks do
    [
      {gettext("Name"), "name"},
      {gettext("Text of the product"), "text"},
      {gettext("SKU"), "sku"},
      {gettext("Tags"), "tags"}
    ]
  end

  defp filter_choices(options) do
    [{gettext("Price"), "price"}, {gettext("In stock"), "in_stock"} | options]
  end

  defp filter_words(filters, options, fields) do
    named = for %{key: key, name: name} <- fields, do: {name, "option:" <> key}
    words = Map.new(filter_choices(options) ++ named, fn {label, value} -> {value, label} end)
    for filter <- filters, do: words[filter] || String.replace_prefix(filter, "option:", "")
  end

  defp search_defaults(%{search: search, options: options, filters: filters}) do
    Map.merge(search, %{
      filters: Enum.reject(filters, &String.starts_with?(&1, "option:custom.")),
      look_choices: looks(),
      filter_choices: filter_choices(options)
    })
  end

  defp same(%{same: text}) do
    case Terms.same(text) do
      {:ok, lines} -> lines
      {:error, _wrong} -> []
    end
  end

  defp purpose("analytics"), do: gettext("Counts visits")
  defp purpose(_marketing), do: gettext("Advertising")

  defp block_chips(block) do
    [
      if(block.plugin,
        do: {:info, gettext("From a plugin")},
        else: {:mute, gettext("Part of Commerce")}
      ),
      {:mute, how_many_on(length(block.pages))}
    ]
  end

  defp setting_note(%{"values" => [_ | _] = values}),
    do: values |> Enum.reject(&(&1 == "")) |> Localized.list()

  defp setting_note(%{"default" => default})
       when default not in [nil, ""] and not is_map(default),
       do: to_string(default)

  defp setting_note(_none), do: nil

  defp how_many_pages(count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} page}}\n* {{{$count} pages}}",
        count: count
      )

  defp how_many_on(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{On {$count} page}}\n* {{On {$count} pages}}",
      count: count
    )
  end

  defp how_many_blocks(count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} block}}\n* {{{$count} blocks}}",
        count: count
      )

  defp how_many_zones(count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} zone}}\n* {{{$count} zones}}",
        count: count
      )

  defp how_many_ways(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} way to pay}}\n* {{{$count} ways to pay}}",
      count: count
    )
  end

  defp how_many_products(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} product}}\n* {{{$count} products}}",
      count: count
    )
  end

  defp how_many_places(count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} place}}\n* {{{$count} places}}",
        count: count
      )

  defp how_many_filters(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} filter}}\n* {{{$count} filters}}",
      count: count
    )
  end

  defp how_many_groups(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} group of words}}\n* {{{$count} groups of words}}",
      count: count
    )
  end
end
