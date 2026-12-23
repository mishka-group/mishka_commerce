# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Languages.Index do
  @moduledoc """
  Languages and currencies of one store, `/admin/dashboard/commerce/languages`.

    * **Languages**: those of the site, each shown in the shop or not (`MishkaCommerce.Store.Helpers.ShopLanguages`), with how much
      of the store is written in it. What counts is a plugin list, `commerce:languages:texts`
      (`MishkaCommerce.Plugin.Texts`), so each area brings its own bar.
    * **Texts that are missing**, one language at a time, drawn once something is counted.
    * **Where each word lives**: your texts, which are rows of the store; the words the pages of the shop say, which are rows of the
      site and are written on the CMS page Translations (`MishkaCommerce.Store.Helpers.RuntimeWords`); and the fixed texts, which are
      in the site's catalogue (`MishkaCommerce.Store.Helpers.FixedTexts`). The last two are counted away from the page.
    * **Money**: the currency the store charges in, and the ones a visitor may read prices in, each with its rate
      (`MishkaCommerce.Store.ShownCurrency`, `MishkaCommerce.Store.Helpers.Rates`). A plugin gives rates, or draws a
      part of its own, at `commerce:languages:markets` (`MishkaCommerce.Plugin.Market`).

  Its two lists read a changed row again where it stands, so the keyboard stays on the switch that was pressed.

  They are one store's, so a master on All stores is asked which one first. A change of anybody shows at once, also a
  language the site takes and a word somebody writes on the page Translations.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.languages")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, Windows}
  alias MishkaCommerce.{Amount, Money, Permissions, Plugins, Settings, Topics}
  alias MishkaCommerce.Helpers.Currencies
  alias MishkaCommerce.Plugin.Market
  alias MishkaCommerce.Store.Helpers.{FixedTexts, Rates, RuntimeWords, ShopLanguages, ShopTexts}
  alias MishkaCommerce.Store.{MissingText, ShopLanguage, ShownCurrency}
  alias MishkaCommerce.Storefront.Kit
  alias MishkaCommerceWeb.{Components, UIAdapter}
  alias MishkaCommerceWeb.Shared.{FormWindow, Refusal, StoreName, StorePick}
  alias MishkaGervaz.Messages
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Toast

  @path "/admin/dashboard/commerce/languages"
  @translations "/admin/dashboard/runtime/translations"
  @words ["translation:updated", "translation:destroyed"]
  @add "commerce-languages-add-currency"
  @rate "commerce-languages-rate"
  @languages "commerce-languages-languages"
  @currencies "commerce-languages-currencies"
  @round "commerce.languages.round_shown"
  @provider "commerce.languages.provider_rates"
  @say "commerce.languages.say_charged"

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    if connected?(socket) do
      Topics.subscribe(["store", "products", "plugins"], user.site_id)

      for topic <- [Languages.topic() | words_topics(user.site_id)],
          do: Phoenix.PubSub.subscribe(MishkaCmsCore.PubSub, topic)
    end

    new_socket =
      socket
      |> assign(
        page_title: gettext("Languages and currencies"),
        site_id: user.site_id,
        site_name: StoreName.of(user.site_id),
        language: nil,
        fixed: nil,
        said: nil,
        rated: nil,
        drawn: nil,
        ids: %{add: @add, rate: @rate, languages: @languages, currencies: @currencies}
      )
      |> read()
      |> drawn()
      |> count_fixed()
      |> count_words()
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()

    {:ok, new_socket}
  end

  defp read(%{assigns: %{site_id: nil}} = socket), do: assign(socket, :rates, nil)

  defp read(%{assigns: %{site_id: site_id}} = socket) do
    languages = Languages.site(site_id)
    rates = Rates.of(site_id)
    markets = Plugins.all(Market, site_id)
    currencies = MishkaCommerce.shown_currencies!(tenant: site_id)

    assign(socket,
      languages: languages,
      shown: ShopLanguages.shown(site_id),
      language: language(socket.assigns.language, languages),
      counted?: ShopTexts.any?(site_id),
      written: first_counted(site_id, languages),
      rates: rates,
      currencies: currencies,
      taken: taken(rates, currencies),
      round?: Settings.get(@round, site_id),
      say?: Settings.get(@say, site_id),
      provider?: Settings.get(@provider, site_id),
      gives_rates?: Enum.any?(markets, &function_exported?(&1, :rates, 2)),
      markets: for(plugin <- markets, info = plugin.info(), info.component, do: info)
    )
  end

  # The second language is where words are missing first.
  defp language(chosen, languages) do
    if chosen in languages, do: chosen, else: List.first(tl(languages), hd(languages))
  end

  defp taken(nil, _currencies), do: []
  defp taken(%{base: base}, currencies), do: [base | Enum.map(currencies, & &1.code)]

  defp count_fixed(%{assigns: %{site_id: nil}} = socket), do: socket

  defp count_fixed(%{assigns: %{languages: languages}} = socket) do
    Messages.start_async(socket, :fixed, fn -> Map.new(languages, &{&1, FixedTexts.count(&1)}) end)
  end

  defp count_words(%{assigns: %{site_id: nil}} = socket), do: socket

  defp count_words(%{assigns: %{site_id: site_id, languages: languages}} = socket) do
    Messages.start_async(socket, :said, fn -> RuntimeWords.counts(site_id, languages) end)
  end

  defp words_topics(nil), do: []
  defp words_topics(_site_id), do: @words

  @impl true
  def handle_async(:said, {:ok, counted}, socket), do: {:noreply, assign(socket, :said, counted)}
  def handle_async(:said, {:exit, _reason}, socket), do: {:noreply, assign(socket, :said, %{})}

  def handle_async(:fixed, {:ok, counted}, socket),
    do: {:noreply, assign(socket, :fixed, counted)}

  def handle_async(:fixed, {:exit, _reason}, socket), do: {:noreply, assign(socket, :fixed, %{})}

  @impl true
  def handle_event("language", %{"option" => language}, socket) do
    if language in socket.assigns.languages,
      do: {:noreply, assign(socket, :language, language)},
      else: {:noreply, socket}
  end

  def handle_event("money", %{"key" => key}, socket) when key in [@round, @provider, @say] do
    %{site_id: site_id, current_user: actor} = socket.assigns

    new_socket =
      case Settings.put(actor, key, not Settings.get(key, site_id), site_id) do
        {:ok, _saved} -> socket |> read() |> refresh()
        {:error, error} -> Toast.push(socket, :error, Refusal.sentence(error))
      end

    {:noreply, new_socket}
  end

  def handle_event("currency_remove_now", %{"id" => id}, socket) do
    new_socket =
      with_currency(socket, id, fn currency, scope ->
        with :ok <- MishkaCommerce.remove_currency(currency, scope),
             do: {:ok, gettext("{$code} is removed.", code: currency.code)}
      end)

    {:noreply, new_socket}
  end

  @impl true
  def handle_info({:store_picked, site_id}, socket),
    do: {:noreply, StorePick.keep(socket, site_id, @path)}

  def handle_info({:row_action, "language_switch", %{"id" => language, "on" => on?}}, socket) do
    %{site_id: site_id, current_user: actor} = socket.assigns

    new_socket =
      case ShopLanguages.show(actor, language, on? == true, site_id) do
        {:ok, _hidden} ->
          socket |> read() |> refresh() |> Toast.push(:ok, language_said(language, on?))

        {:error, error} ->
          Toast.push(socket, :error, Refusal.sentence(error))
      end

    {:noreply, new_socket}
  end

  def handle_info({:row_action, "currency_switch", %{"id" => id, "on" => on?}}, socket) do
    new_socket =
      with_currency(socket, id, fn %{code: code} = currency, scope ->
        with {:ok, _currency} <-
               MishkaCommerce.switch_currency(currency, %{on: on? == true}, scope),
             do: {:ok, currency_said(code, on?)}
      end)

    {:noreply, new_socket}
  end

  def handle_info({:row_action, "currency_rate", %{"id" => id}}, socket) do
    new_socket =
      case MishkaCommerce.shown_currency(id, scope(socket)) do
        {:ok, currency} ->
          assign(socket, :rated, currency)

        {:error, error} ->
          socket
          |> Windows.close(@rate)
          |> read()
          |> refresh()
          |> Toast.push(:error, Refusal.sentence(error))
      end

    {:noreply, new_socket}
  end

  def handle_info({:row_action, "currency_remove", %{"id" => id}}, socket) do
    new_socket =
      with_currency(socket, id, fn %{code: code}, _scope ->
        {:ask,
         [
           title: gettext("Remove {$code}?", code: code),
           body: gettext("Visitors no longer read prices in it, and its rate is gone."),
           tone: :danger,
           confirm_label: gettext("Remove")
         ]}
      end)

    {:noreply, new_socket}
  end

  def handle_info({:form_saved, mode, %ShownCurrency{code: code}}, socket) do
    new_socket = socket |> read() |> refresh() |> Toast.push(:ok, saved_said(mode, code))
    {:noreply, new_socket}
  end

  def handle_info({:commerce, _area, _moment, _about}, socket) do
    new_socket = socket |> read() |> refresh()
    {:noreply, new_socket}
  end

  def handle_info({:site_languages_changed, _site_id}, socket) do
    new_socket = socket |> read() |> refresh() |> count_fixed() |> count_words()
    {:noreply, new_socket}
  end

  def handle_info(%Phoenix.Socket.Broadcast{topic: topic, payload: payload}, socket)
      when topic in @words do
    if concerns?(payload, socket.assigns.site_id),
      do: {:noreply, count_words(socket)},
      else: {:noreply, socket}
  end

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp concerns?(%{data: %{site_id: site_id}}, ours), do: site_id in [nil, ours]
  defp concerns?(_another, _ours), do: false

  # The row is read again as the person who pressed, so an id of another store finds nothing.
  defp with_currency(socket, id, fun) do
    scope = scope(socket)

    with {:ok, currency} <- MishkaCommerce.shown_currency(id, scope),
         {:ok, sentence} <- fun.(currency, scope) do
      socket |> read() |> refresh() |> Toast.push(:ok, sentence)
    else
      {:ask, question} ->
        Ask.ask(socket, question, nil, "currency_remove_now", %{"id" => id})

      {:error, error} ->
        socket |> read() |> refresh() |> Toast.push(:error, Refusal.sentence(error))
    end
  end

  defp scope(%{assigns: %{site_id: site_id, current_user: actor}}),
    do: [tenant: site_id, actor: actor]

  defp refresh(%{assigns: %{site_id: nil}} = socket), do: socket

  defp refresh(%{assigns: %{drawn: before}} = socket) do
    %{assigns: %{drawn: now} = assigns} = new_socket = drawn(socket)
    redraw(@languages, before.languages, now.languages)
    redraw(@currencies, before.currencies, now.currencies)

    if assigns.counted?,
      do: send_update(Table, id: missing(assigns.language), gervaz_refresh: true)

    new_socket
  end

  defp drawn(%{assigns: %{site_id: nil}} = socket), do: socket

  defp drawn(%{assigns: %{languages: languages, currencies: currencies}} = socket),
    do: assign(socket, :drawn, %{languages: languages, currencies: Enum.map(currencies, & &1.id)})

  # A list of the same rows, or of fewer, is read again in place. A new row or another order draws all of it.
  defp redraw(id, before, now) do
    if now != [] and now == Enum.filter(before, &(&1 in now)),
      do: Table.touch(id, before),
      else: send_update(Table, id: id, gervaz_refresh: true)
  end

  defp missing(language), do: "commerce-languages-missing-" <> language

  defp language_said(language, true),
    do: gettext("The shop is shown in {$language}.", language: Languages.name(language))

  defp language_said(language, _off),
    do: gettext("The shop is no longer shown in {$language}.", language: Languages.name(language))

  defp currency_said(code, true), do: gettext("Visitors can read prices in {$code}.", code: code)

  defp currency_said(code, _off),
    do: gettext("Prices are no longer shown in {$code}.", code: code)

  defp saved_said(:create, code), do: currency_said(code, true)
  defp saved_said(_update, code), do: gettext("The rate of {$code} is saved.", code: code)

  defp stats(%{languages: languages, shown: shown, rates: %{base: base} = rates} = assigns) do
    codes = Rates.codes(rates)

    [
      %{
        label: gettext("Languages"),
        value: Localized.number(length(shown)),
        note: shown |> Enum.map(&Languages.name/1) |> Localized.list(),
        icon: "lang",
        testid: "commerce-languages-stat-languages"
      }
    ] ++
      written(assigns.written, languages) ++
      [
        %{
          label: gettext("Charged in"),
          value: base,
          note: gettext("one currency for each store"),
          icon: "coin",
          tone: :mute,
          testid: "commerce-languages-stat-base"
        },
        %{
          label: gettext("Also shown in"),
          value: Localized.number(length(codes)),
          note: if(codes == [], do: gettext("no other currency"), else: Localized.list(codes)),
          icon: "globe",
          tone: :ok,
          testid: "commerce-languages-stat-shown"
        }
      ]
  end

  # The first thing that is counted, in the second language of the site.
  defp first_counted(_site_id, [_only]), do: nil

  defp first_counted(site_id, [_main, second | _others]) do
    counted = ShopTexts.counts(site_id, [second])
    Enum.find(counted[second] || [], &(&1.all > 0))
  end

  defp written(nil, _languages), do: []

  defp written(%{label: label, done: done, all: all}, [_main, second | _others]) do
    [
      %{
        label: gettext("{$what} in {$language}", what: label, language: Languages.name(second)),
        value: Localized.number(div(done * 100, all) / 100, format: :percent),
        note: gettext("{$done} of {$all}", done: done, all: all),
        icon: "check",
        tone: if(done == all, do: :ok, else: :warn),
        testid: "commerce-languages-stat-written"
      }
    ]
  end

  attr(:row, :map, required: true)
  attr(:words, :string, required: true)
  attr(:testid, :string, required: true)
  slot(:inner_block)

  @spec counted_row(map()) :: Phoenix.LiveView.Rendered.t()
  defp counted_row(assigns) do
    ~H"""
    <div
      class="grid grid-cols-[110px_minmax(0,1fr)_auto] items-center gap-3 border-b border-[#f0efea] py-[9px] last:border-b-0"
      data-testid={@testid}
    >
      <span class="text-[12.5px] font-bold text-[#17161a]">{@row.name}</span>
      <Components.meter
        value={@row.done}
        max={@row.all}
        label={@row.name}
        shown={@words}
        tone={if @row.done == @row.all, do: :ok, else: :warn}
        class="h-1.5 w-full"
      />
      <span class={[
        "text-xs font-medium",
        (@row.done == @row.all && "text-[#177a53]") || "text-[#8a5a00]"
      ]}>
        {@words}
      </span>
      {render_slot(@inner_block)}
    </div>
    """
  end

  defp fixed_rows(languages, fixed) do
    for language <- languages, {done, all} <- [Map.get(fixed, language, {0, 0})], all > 0 do
      %{code: language, name: Languages.name(language), done: done, all: all}
    end
  end

  defp words_said(%{done: all, all: all}), do: gettext("All of them")

  defp words_said(%{done: done, all: all}),
    do: gettext("{$count} of {$all} in English", count: all - done, all: all)

  defp unshipped?(%{done: all, all: all}), do: false
  defp unshipped?(%{code: language}), do: not Kit.ships?(language)

  defp unshipped_said(%{name: name, done: done, all: all}) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{Commerce brings no words of the pages in {$language}. {$count} is not written yet and shows in another language.}}
      *   {{Commerce brings no words of the pages in {$language}. {$count} are not written yet and show in another language.}}\
      """,
      count: all - done,
      language: name
    )
  end

  defp fixed_said(%{done: all, all: all}),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{The one text}}\n* {{All {$count} texts}}",
        count: all
      )

  defp fixed_said(%{done: done, all: all}),
    do: gettext("{$count} of {$all} not in the catalogue", count: all - done, all: all)

  defp example(%{base: base}), do: base |> Rates.example() |> Amount.words()

  defp cms_settings?(user), do: may?(user, ["admin:dashboard:setting"])
  defp translations?(user), do: may?(user, ["admin:dashboard:runtime:translation"])
  defp translations, do: @translations
  defp translations(language), do: "#{@translations}?translations_filter_language=#{language}"
  defp settings?(user), do: may?(user, Permissions.names(:settings))
  defp may?(user, names), do: MishkaCmsCore.Settings.permitted?(%{permission: names}, user)

  defp said_of(%{shown: languages, rates: %{base: base} = rates}) do
    gettext("{$languages} and {$currencies}. Charged in {$currency}, whatever the visitor sees.",
      languages: how_many_languages(length(languages)),
      currencies: how_many_currencies(length(Rates.codes(rates)) + 1),
      currency: base
    )
  end

  defp said_of(_no_store), do: gettext("The languages of the shop and the money a visitor reads.")

  defp how_many_languages(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} language}}\n* {{{$count} languages}}",
      count: count
    )
  end

  defp how_many_currencies(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} currency}}\n* {{{$count} currencies}}",
      count: count
    )
  end
end
