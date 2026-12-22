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
    * **Fixed texts**: how many of the words Commerce ships with are in the site's catalogue
      (`MishkaCommerce.Store.Helpers.FixedTexts`), counted away from the page.
    * **Money**: the currency the store charges in, and the ones a visitor may read prices in, each with its rate
      (`MishkaCommerce.Store.ShownCurrency`, `MishkaCommerce.Store.Helpers.Rates`). A plugin gives rates, or draws a
      part of its own, at `commerce:languages:markets` (`MishkaCommerce.Plugin.Market`).

  They are one store's, so a master on All stores is asked which one first. A change of anybody shows at once.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.languages")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, Windows}
  alias MishkaCommerce.Helpers.Currencies
  alias MishkaCommerce.{Money, Plugins, Settings, Topics}
  alias MishkaCommerce.Plugin.Market
  alias MishkaCommerce.Store.Helpers.{FixedTexts, Rates, ShopLanguages, ShopTexts}
  alias MishkaCommerce.Store.{MissingText, ShopLanguage, ShownCurrency}
  alias MishkaCommerceWeb.{Components, UIAdapter}
  alias MishkaCommerceWeb.Shared.{FormWindow, Refusal, StorePick}
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Toast

  @path "/admin/dashboard/commerce/languages"
  @add "commerce-languages-add-currency"
  @rate "commerce-languages-rate"
  @languages "commerce-languages-languages"
  @currencies "commerce-languages-currencies"
  @round "commerce.languages.round_shown"
  @provider "commerce.languages.provider_rates"

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    if connected?(socket) do
      Topics.subscribe(["store", "products", "plugins"], user.site_id)
      Phoenix.PubSub.subscribe(MishkaCmsCore.PubSub, Languages.topic())
    end

    new_socket =
      socket
      |> assign(
        page_title: gettext("Languages and currencies"),
        site_id: user.site_id,
        site_name: site_name(user.site_id),
        language: nil,
        fixed: nil,
        rated: nil,
        ids: %{add: @add, rate: @rate, languages: @languages, currencies: @currencies}
      )
      |> read()
      |> count_fixed()
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()

    {:ok, new_socket}
  end

  defp site_name(nil), do: nil

  defp site_name(site_id) do
    case SiteState.get(site_id) do
      {:ok, %{name: name}} -> name
      {:error, :not_found} -> gettext("this store")
    end
  end

  defp read(%{assigns: %{site_id: nil}} = socket), do: assign(socket, :rates, nil)

  defp read(%{assigns: %{site_id: site_id}} = socket) do
    languages = Languages.site(site_id)
    rates = Rates.of(site_id)
    markets = Plugins.all(Market, site_id)

    assign(socket,
      languages: languages,
      shown: ShopLanguages.shown(site_id),
      language: language(socket.assigns.language, languages),
      counted?: ShopTexts.any?(site_id),
      rates: rates,
      taken: taken(rates, site_id),
      round?: Settings.get(@round, site_id),
      provider?: Settings.get(@provider, site_id),
      gives_rates?: Enum.any?(markets, &function_exported?(&1, :rates, 2)),
      markets: for(plugin <- markets, info = plugin.info(), info.component, do: info)
    )
  end

  # The second language is where words are missing first.
  defp language(chosen, languages) do
    case chosen in languages do
      true -> chosen
      false -> List.first(tl(languages), hd(languages))
    end
  end

  defp taken(nil, _site_id), do: []

  defp taken(%{base: base}, site_id),
    do: [base | Enum.map(MishkaCommerce.shown_currencies!(tenant: site_id), & &1.code)]

  defp count_fixed(%{assigns: %{site_id: nil}} = socket), do: socket

  defp count_fixed(%{assigns: %{languages: languages}} = socket) do
    start_async(socket, :fixed, fn -> Map.new(languages, &{&1, FixedTexts.count(&1)}) end)
  end

  @impl true
  def handle_async(:fixed, {:ok, counted}, socket),
    do: {:noreply, assign(socket, :fixed, counted)}

  def handle_async(:fixed, {:exit, _reason}, socket), do: {:noreply, assign(socket, :fixed, %{})}

  @impl true
  def handle_event("language", %{"option" => language}, socket) do
    case language in socket.assigns.languages do
      true -> {:noreply, assign(socket, :language, language)}
      false -> {:noreply, socket}
    end
  end

  def handle_event("money", %{"key" => key}, socket) when key in [@round, @provider] do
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
      with_currency(socket, id, fn currency, _scope -> {:open, currency} end)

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

  def handle_info({:form_saved, mode, %ShownCurrency{code: code}}, socket),
    do: {:noreply, socket |> read() |> refresh() |> Toast.push(:ok, saved_said(mode, code))}

  def handle_info({:commerce, _area, _moment, _about}, socket),
    do: {:noreply, socket |> read() |> refresh()}

  def handle_info({:site_languages_changed, _site_id}, socket),
    do: {:noreply, socket |> read() |> refresh() |> count_fixed()}

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  # The row is read again as the person who pressed, so an id of another store finds nothing.
  defp with_currency(%{assigns: %{site_id: site_id, current_user: actor}} = socket, id, fun) do
    scope = [tenant: site_id, actor: actor]

    with {:ok, currency} <- MishkaCommerce.shown_currency(id, scope),
         {:ok, sentence} <- fun.(currency, scope) do
      socket |> read() |> refresh() |> Toast.push(:ok, sentence)
    else
      {:open, currency} -> socket |> assign(:rated, currency) |> FormWindow.show(@rate, id)
      {:ask, question} -> Ask.ask(socket, question, nil, "currency_remove_now", %{"id" => id})
      {:error, error} -> socket |> refresh() |> Toast.push(:error, Refusal.sentence(error))
    end
  end

  defp refresh(%{assigns: %{site_id: nil}} = socket), do: socket

  defp refresh(%{assigns: %{language: language, counted?: counted?}} = socket) do
    missing = if counted?, do: [missing(language)], else: []

    for id <- [@languages, @currencies | missing],
        do: send_update(Table, id: id, gervaz_refresh: true)

    socket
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
        note: Enum.map_join(shown, ", ", &Languages.name/1),
        icon: "lang",
        testid: "commerce-languages-stat-languages"
      }
    ] ++
      written(assigns.site_id, languages) ++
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
          note: if(codes == [], do: gettext("no other currency"), else: Enum.join(codes, ", ")),
          icon: "globe",
          tone: :ok,
          testid: "commerce-languages-stat-shown"
        }
      ]
  end

  # The first thing that is counted, in the second language of the site.
  defp written(_site_id, [_only]), do: []

  defp written(site_id, [_main, second | _others]) do
    counted = ShopTexts.counts(site_id, [second])

    case Enum.find(counted[second] || [], &(&1.all > 0)) do
      %{label: label, done: done, all: all} ->
        [
          %{
            label:
              gettext("{$what} in {$language}", what: label, language: Languages.name(second)),
            value: Localized.number(div(done * 100, all) / 100, format: :percent),
            note: gettext("{$done} of {$all}", done: done, all: all),
            icon: "check",
            tone: if(done == all, do: :ok, else: :warn),
            testid: "commerce-languages-stat-written"
          }
        ]

      nil ->
        []
    end
  end

  defp fixed_rows(languages, fixed) do
    for language <- languages, {done, all} <- [Map.get(fixed, language, {0, 0})], all > 0 do
      %{code: language, name: Languages.name(language), done: done, all: all}
    end
  end

  defp fixed_said(%{done: all, all: all}),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{The one text}}\n* {{All {$count} texts}}",
        count: all
      )

  defp fixed_said(%{done: done, all: all}),
    do: gettext("{$count} of {$all} not in the catalogue", count: all - done, all: all)

  defp example(%{base: base}), do: base |> Rates.example() |> Money.format()

  defp cms_settings?(user),
    do: MishkaCmsCore.Settings.permitted?(%{permission: ["admin:dashboard:setting"]}, user)
end
