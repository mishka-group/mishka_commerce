# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Emails.Index do
  @moduledoc """
  The emails one store sends to its buyers, `/admin/dashboard/commerce/emails`: each with its switch, its words in every language of the
  shop and how it looks, what was sent and what came back, who the emails come from, and what the team is told.

  The preview and the test have a sample in them, never an order of a buyer. The list of what was sent shows an address only to who may
  see orders or customers (`MishkaCommerce.Mail.Letter`). A master on All stores picks the store first.

  A plugin joins with an email (`MishkaCommerce.Plugin.Email`), a word in braces (`MishkaCommerce.Plugin.EmailWord`), another way
  than by email (`MishkaCommerce.Plugin.EmailChannel`), or a part at the campaigns (`commerce:emails:campaigns`).
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.emails")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.{Localized, Sidebar}
  alias MishkaCmsCore.Runtime.{Languages, Translations}
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, Windows}
  alias MishkaCommerce.{Events, Plugins, Settings, Topics}

  alias MishkaCommerce.Mail.{
    Area,
    Braces,
    Domains,
    EmailRow,
    EmailText,
    Kind,
    Letter,
    LinkPages,
    Sample,
    Sender,
    SenderForm,
    Sent,
    Templates,
    TestAddressForm,
    TextsExport,
    Words,
    Writer
  }

  alias MishkaCommerce.Plugin.EmailChannel
  alias MishkaCommerce.Store.Helpers.ShopLanguages
  alias MishkaCommerce.Store.IoRequest
  alias MishkaCommerceWeb.{Components, Design, EmailTextsExportController, Slots, UIAdapter}
  alias MishkaCommerceWeb.Parts.Emails.{Cells, Preview}

  alias MishkaCommerceWeb.Shared.{
    FormWindow,
    IoButton,
    IoForm,
    Paced,
    Refusal,
    StoreName,
    StorePick,
    StoreSwitch
  }

  alias MishkaGervaz.Messages
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Toast

  @path "/admin/dashboard/commerce/emails"
  @settings "/admin/dashboard/commerce/settings"
  @translations "/admin/dashboard/runtime/translations"
  @extend "/admin/dashboard/commerce/extend"
  @automation "/admin/dashboard/automation"
  @list "commerce-emails-list"
  @letters "commerce-emails-letters"
  @windows %{
    text: "commerce-emails-text",
    trial: "commerce-emails-trial",
    sender: "commerce-emails-sender",
    test: "commerce-emails-test-address",
    record: "commerce-emails-record"
  }
  @notices ["commerce.notices.order", "commerce.notices.stock"]
  @test_address "commerce.emails.test_address"

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    if connected?(socket), do: Topics.subscribe(["emails", "plugins"], user.site_id)

    new_socket =
      socket
      |> assign(
        page_title: gettext("Emails"),
        site_id: user.site_id,
        site_name: StoreName.of(user.site_id),
        rules: StoreSwitch.rules(Area),
        notices: @notices,
        windows: @windows,
        list_id: @list,
        letters_id: @letters,
        automation: open_to(user, @automation),
        extend: open_to(user, @extend),
        look: open_to(user, @settings),
        translations: open_to(user, @translations),
        email: nil,
        language: nil,
        records: nil,
        record: nil,
        download: nil
      )
      |> read()
      |> look_up()
      |> Paced.attach(&refresh/1)
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()

    {:ok, new_socket}
  end

  defp open_to(user, path) do
    item = Enum.find(Sidebar.collect().items, &(&1.path == path))
    if item && Sidebar.visible_to?(item, user), do: path
  end

  defp read(%{assigns: %{site_id: nil}} = socket), do: assign(socket, :store?, false)

  defp read(%{assigns: %{site_id: site_id}} = socket) do
    case MishkaCommerce.public_store_profile(tenant: site_id, not_found_error?: false) do
      {:ok, %{currency: _currency}} ->
        kinds = Kind.all(site_id)
        changed = Templates.all(site_id)

        socket
        |> assign(
          store?: true,
          kinds: kinds,
          on: Enum.count(kinds, &Templates.on?(&1, changed[&1.key])),
          languages: ShopLanguages.shown(site_id),
          numbers: Sent.numbers(kinds, site_id),
          stop_page?: LinkPages.stoppable?(site_id),
          sender: Sender.of(site_id),
          sender?: Sender.allowed?(socket.assigns.current_user, site_id),
          test_address: Settings.get(@test_address, site_id),
          channels: Plugins.infos(EmailChannel, site_id),
          told: Map.new(@notices, &{&1, Settings.get(&1, site_id)})
        )
        |> picture(changed)

      _no_store ->
        assign(socket, :store?, false)
    end
  end

  defp picture(
         %{assigns: %{site_id: site_id, kinds: kinds, languages: languages}} = socket,
         changed
       ) do
    kind = Enum.find(kinds, hd(kinds), &(&1.key == socket.assigns.email))
    language = Enum.find(languages, hd(languages), &(&1 == socket.assigns.language))
    template = changed[kind.key]
    words = Templates.words(kind, template, language, site_id)
    code = template && template.code
    about = Sample.about(kind, language, site_id)

    assign(socket,
      email: kind.key,
      language: language,
      shown: %{
        kind: kind,
        words: words,
        code: code,
        about: about,
        braces: Braces.known(kind, site_id),
        written?: words.language == language,
        sheet: Writer.sheet(kind, words, code, about)
      }
    )
  end

  defp look_up(%{assigns: %{store?: true, sender: %{address: address}}} = socket) do
    if connected?(socket),
      do: Messages.start_async(socket, :records, fn -> Domains.check(address) end),
      else: socket
  end

  defp look_up(socket), do: socket

  @impl true
  def handle_async(:records, {:ok, records}, %{assigns: %{record: open}} = socket) do
    record = open && Enum.find(records, &(&1.kind == open.kind))
    {:noreply, assign(socket, records: records, record: record)}
  end

  def handle_async(:records, {:exit, _reason}, socket),
    do: {:noreply, assign(socket, :records, [])}

  @impl true
  def handle_event("pick", %{"email" => email}, socket),
    do: {:noreply, shown(assign(socket, :email, email))}

  def handle_event("language", %{"option" => language}, socket),
    do: {:noreply, shown(assign(socket, :language, language))}

  def handle_event("setting", %{"key" => key}, socket) when key in @notices do
    undo = fn _on? -> {:setting, key} end
    {:noreply, StoreSwitch.flip(socket, key, Area, &read/1, undo: undo)}
  end

  def handle_event("email_stop", %{"id" => key}, socket),
    do: {:noreply, switch(socket, key, false)}

  def handle_event("text_ours", _params, socket) do
    %{shown: %{kind: kind}, language: language} = socket.assigns

    question = [
      title: gettext("Take your text away?"),
      body:
        gettext(
          "Buyers no longer get your text of \"{$email}\" in {$language}, but its translation, or the English one.",
          email: Cells.words(kind.label),
          language: Languages.name(language)
        ),
      confirm_label: gettext("Take it away")
    ]

    values = %{"id" => kind.key, "language" => language}
    {:noreply, Ask.ask(socket, question, nil, "text_reset", values)}
  end

  def handle_event("translations", _params, %{assigns: %{translations: "" <> page}} = socket) do
    %{shown: %{kind: kind}, language: language, site_id: site_id} = socket.assigns
    :ok = Translations.register(site_id, Words.of(kind))
    to = path(socket, "#{page}?translations_filter_language=#{language}")
    {:noreply, push_navigate(socket, to: to)}
  end

  def handle_event("text_reset", %{"id" => key, "language" => language}, socket) do
    before = key |> Templates.of(socket.assigns.site_id) |> Templates.kept()

    new_socket =
      case Templates.reset(key, language, opts(socket)) do
        {:ok, _template} ->
          said = gettext("Your text is taken away.")
          socket |> refresh() |> Toast.push(:ok, said, undo: {:text, key, before})

        {:error, error} ->
          refused(socket, error)
      end

    {:noreply, new_socket}
  end

  def handle_event("record", %{"kind" => kind}, socket) do
    case Enum.find(socket.assigns.records || [], &(to_string(&1.kind) == kind)) do
      nil ->
        {:noreply, socket}

      record ->
        new_socket = assign(socket, :record, record)
        {:noreply, Windows.open(new_socket, @windows.record, :drawer)}
    end
  end

  def handle_event("records_again", _params, socket), do: {:noreply, look_up(socket)}

  @impl true
  def handle_info({:store_picked, site_id}, socket),
    do: {:noreply, StorePick.keep(socket, site_id, @path)}

  def handle_info({:row_action, "switch", %{"id" => key, "on" => on?}}, socket) do
    case Enum.find(socket.assigns.kinds, &(&1.key == key)) do
      nil ->
        {:noreply, refresh(socket)}

      %{needed: true, label: label} when on? != true ->
        question = [
          title: gettext("Stop sending \"{$email}\"?", email: Cells.words(label)),
          body:
            gettext(
              "Buyers expect this email. In some countries the confirmation of an order must be sent."
            ),
          tone: :danger,
          confirm_label: gettext("Stop sending it")
        ]

        {:noreply, Ask.ask(socket, question, nil, "email_stop", %{"id" => key})}

      _another ->
        {:noreply, switch(socket, key, on? == true)}
    end
  end

  def handle_info({:row_action, "letter_again", %{id: id}}, socket),
    do: {:noreply, again(socket, id)}

  def handle_info({:row_action, "letter_again", %{"id" => id}}, socket),
    do: {:noreply, again(socket, id)}

  def handle_info({:form_saved, :create, %EmailText{} = saved}, socket) do
    said =
      gettext("{$email} has a new text in {$language}.",
        email: name(socket, saved.email),
        language: Languages.name(saved.language)
      )

    undo = [undo: {:text, saved.email, saved.before}]
    new_socket = socket |> refresh() |> Toast.push(:ok, said, undo)
    {:noreply, new_socket}
  end

  def handle_info({:form_saved, :create, %Letter{trial: true} = letter}, socket) do
    said =
      gettext("A test of \"{$email}\" is on its way to {$address}.",
        email: name(socket, letter.email),
        address: to_string(socket.assigns.current_user.email)
      )

    new_socket = socket |> refresh() |> Toast.push(:ok, said)
    {:noreply, new_socket}
  end

  def handle_info({:form_saved, :create, %SenderForm{name: name, before: before}}, socket) do
    said = gettext("Emails come from {$name} now.", name: name)

    new_socket = socket |> read() |> look_up() |> Toast.push(:ok, said, undo: {:sender, before})
    {:noreply, new_socket}
  end

  def handle_info({:form_saved, :create, %TestAddressForm{address: address}}, socket) do
    said =
      if address,
        do: gettext("The emails of test orders go to {$address} now.", address: address),
        else: gettext("The emails of test orders go to nobody now.")

    new_socket = socket |> read() |> Toast.push(:ok, said)
    {:noreply, new_socket}
  end

  def handle_info({:form_saved, :create, %IoRequest{columns: columns}}, socket) do
    new_socket =
      socket
      |> assign(:download, EmailTextsExportController.path(socket.assigns.site_id, columns))
      |> Toast.push(:ok, gettext("The file is on its way to your downloads."))

    {:noreply, new_socket}
  end

  def handle_info({:toast_undo, {:switch, key, on?}}, socket),
    do: {:noreply, switch(socket, key, on?)}

  def handle_info({:toast_undo, {:setting, key}}, socket),
    do: {:noreply, StoreSwitch.flip(socket, key, Area, &read/1)}

  def handle_info({:toast_undo, {:text, key, before}}, socket) do
    case Templates.put_back(key, before, opts(socket)) do
      {:ok, _template} -> {:noreply, refresh(socket)}
      {:error, error} -> {:noreply, refused(socket, error)}
    end
  end

  def handle_info({:toast_undo, {:sender, before}}, socket) do
    %{current_user: actor, site_id: site_id} = socket.assigns

    case Sender.put(actor, site_id, before) do
      :ok -> {:noreply, look_up(read(socket))}
      {:error, error} -> {:noreply, refused(socket, error)}
    end
  end

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp shown(%{assigns: %{store?: true, site_id: site_id}} = socket),
    do: picture(socket, Templates.all(site_id))

  defp shown(socket), do: socket

  defp opts(%{assigns: %{site_id: site_id, current_user: actor}}),
    do: [tenant: site_id, actor: actor]

  defp switch(socket, key, on?) do
    case Templates.switch(key, on?, opts(socket)) do
      {:ok, _template} ->
        {tone, said} = switched(name(socket, key), on?)
        socket |> refresh() |> Toast.push(tone, said, undo: {:switch, key, not on?})

      {:error, error} ->
        socket |> refresh() |> refused(error)
    end
  end

  defp switched(name, true), do: {:ok, gettext("\"{$email}\" is sent again.", email: name)}

  defp switched(name, false),
    do: {:warn, gettext("\"{$email}\" is not sent any more.", email: name)}

  defp again(socket, id) do
    case MishkaCommerce.send_letter_again(%{letter_id: id}, opts(socket)) do
      {:ok, _letter} ->
        socket |> refresh() |> Toast.push(:ok, gettext("The email is on its way once more."))

      {:error, error} ->
        refused(socket, error)
    end
  end

  defp name(%{assigns: %{kinds: kinds}}, key) do
    case Enum.find(kinds, &(&1.key == key)) do
      nil -> key
      kind -> Cells.words(kind.label)
    end
  end

  defp refused(socket, error), do: Toast.push(socket, :error, Refusal.sentence(error))

  defp refresh(%{assigns: %{store?: false}} = socket), do: read(socket)

  defp refresh(socket) do
    new_socket = read(socket)

    if new_socket.assigns.store? do
      Table.touch(@list, Enum.map(new_socket.assigns.kinds, & &1.key))
      send_update(Table, id: @letters, gervaz_refresh: true)
    end

    new_socket
  end

  defp said_of(%{store?: true} = assigns) do
    gettext("{$on} of {$emails} are on, in {$languages}. {$sent} sent in the last 30 days.",
      on: assigns.on,
      emails: how_many_emails(length(assigns.kinds)),
      languages: how_many_languages(length(assigns.languages)),
      sent: assigns.numbers.sent
    )
  end

  defp said_of(_no_store), do: gettext("The emails the shop sends to its buyers.")

  defp how_many_emails(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} email}}\n* {{{$count} emails}}",
      count: count
    )
  end

  defp how_many_languages(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} language}}\n* {{{$count} languages}}",
      count: count
    )
  end

  defp stats(%{sent: sent, opens?: opens?, missed: missed} = numbers) do
    [
      %{
        label: gettext("Sent, 30 days"),
        value: Localized.number(sent),
        note: gettext("to buyers"),
        icon: "send",
        testid: "commerce-emails-stat-sent"
      },
      %{
        label: gettext("Opened"),
        value: if(opens?, do: Cells.percent(numbers.opened / sent), else: "–"),
        note:
          if(opens?,
            do: gettext("of the emails that arrived"),
            else: gettext("your email provider does not tell")
          ),
        icon: "eye",
        tone: :ok,
        testid: "commerce-emails-stat-opened"
      },
      most(numbers.most),
      %{
        label: gettext("Did not arrive"),
        value: Localized.number(missed),
        note: gettext("not sent, or came back"),
        icon: "warn",
        tone: if(missed > 0, do: :bad, else: :mute),
        testid: "commerce-emails-stat-missed"
      }
    ]
  end

  defp most(best) do
    {value, note} =
      case best do
        nil -> {"–", gettext("nothing was opened yet")}
        {kind, share} -> {Cells.percent(share), Cells.words(kind.label)}
      end

    %{
      label: gettext("Most opened"),
      value: value,
      note: note,
      icon: "star",
      tone: :warn,
      testid: "commerce-emails-stat-most"
    }
  end

  defp languages(languages) do
    for code <- languages do
      label =
        if Enum.count_until(languages, 4) > 3, do: String.upcase(code), else: Languages.name(code)

      %{value: code, label: label}
    end
  end

  defp source(:own), do: gettext("Your own text.")
  defp source(:translations), do: gettext("The text of the page Translations.")
  defp source(:english), do: gettext("The English text it came with.")

  defp not_written(%{shown: %{words: words}, language: language}) do
    gettext("Not written in {$language} yet. The buyer gets the {$other} text.",
      language: Languages.name(language),
      other: Languages.name(words.language)
    )
  end

  defp text_defaults(%{shown: shown, language: language}) do
    %{
      email: shown.kind.key,
      language: language,
      heading: shown.words.heading,
      text: shown.words.text,
      code: shown.code,
      takes_code: shown.kind.takes_code,
      braces: shown.braces
    }
  end

  defp trial_defaults(%{kinds: kinds, languages: languages} = assigns) do
    %{
      email: assigns.email,
      language: assigns.language,
      email_choices: Cells.choices(kinds),
      language_choices: Enum.map(languages, &{Languages.name(&1), &1})
    }
  end

  defp record_name(kind), do: kind |> to_string() |> String.upcase()

  defp record_says(:spf, domain),
    do: gettext("Says which servers may send for {$domain}", domain: domain)

  defp record_says(:dkim, _domain), do: gettext("Signs each email so nobody can change it")
  defp record_says(:dmarc, _domain), do: gettext("Tells mailboxes what to do with a fake")

  defp record_pill(:passes), do: Design.pill(:ok, gettext("Found"))
  defp record_pill(:missing), do: Design.pill(:warn, gettext("Missing"))
  defp record_pill(:unknown), do: Design.pill(:mute, gettext("Not known"))

  defp record_help(%{state: :passes}), do: gettext("Nothing to do. The record is there.")

  defp record_help(%{state: :missing}) do
    gettext(
      "Without it some mailboxes put the emails of the shop in the junk folder. Your email provider shows the value. Add the record where the domain is managed, then check again."
    )
  end

  defp record_help(%{kind: :dkim}) do
    gettext(
      "Its name is one your email provider picks, and none of the usual ones is there. Look for it on the page of your provider."
    )
  end

  defp record_help(_unknown),
    do: gettext("The name server did not answer. Check again in a minute.")
end
