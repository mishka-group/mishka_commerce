# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Developers.Index do
  @moduledoc """
  For who connects the store with another system, `/admin/dashboard/commerce/developers`.

    * **API keys** (`MishkaCommerce.Extend.ApiKey`): made, shown once, revoked. The address of the API is said once it answers.
    * **Webhooks** (`MishkaCommerce.Extend.Webhook`): where the store tells what happened, each call signed with a secret that
      is shown once too.
    * **Deliveries** (`MishkaCommerce.Extend.WebhookDelivery`): each call with its answer. One that was lost is sent again here.
    * **The events**, with the body each sends (`MishkaCommerce.Extend.Outward`), and the moments of the server for who writes a
      plugin.

  The key and the secret live in the assigns of the page from the save until the person closes the window, and nowhere after.
  A plugin adds a tool of its own at `commerce:developers:tools`.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.developers")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, Windows}
  alias MishkaCommerce.{Events, Plugins, Topics}
  alias MishkaCommerce.Extend.{ApiKey, Body, Installed, Outward, Points, Sending}
  alias MishkaCommerce.Extend.Changes.Send
  alias MishkaCommerce.Extend.{Webhook, WebhookDelivery}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerceWeb.{Components, Design, Slots, UIAdapter}
  alias MishkaCommerceWeb.Parts.Extend.{HookWords, KeyCells, PointsMap}
  alias MishkaCommerceWeb.Shared.{FormWindow, Paced, Refusal, StoreName, StorePick}
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Toast
  alias Phoenix.LiveView.JS

  @path "/admin/dashboard/commerce/developers"
  @tables %{
    keys: "commerce-developers-keys",
    hooks: "commerce-developers-hooks",
    deliveries: "commerce-developers-deliveries"
  }
  @windows %{
    key: "commerce-developers-key",
    hook: "commerce-developers-hook",
    once: "commerce-developers-once",
    body: "commerce-developers-body"
  }
  @moments 9

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    if connected?(socket), do: Topics.subscribe(["deliveries", "plugins"], user.site_id)

    new_socket =
      socket
      |> assign(
        page_title: gettext("Developers"),
        site_id: user.site_id,
        site_name: StoreName.of(user.site_id),
        tables: @tables,
        windows: @windows,
        only: "all",
        once: nil,
        body: nil
      )
      |> read()
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> Paced.attach(&refresh/1)

    {:ok, new_socket}
  end

  defp read(%{assigns: %{site_id: nil}} = socket), do: assign(socket, store?: false)

  defp read(%{assigns: %{site_id: site_id}} = socket) do
    case MishkaCommerce.public_store_profile(tenant: site_id, not_found_error?: false) do
      {:ok, %{currency: _currency}} ->
        scope = Reader.opts(socket.assigns.current_user)

        assign(socket,
          store?: true,
          keys: MishkaCommerce.api_keys!([load: [:live]] ++ scope),
          hooks: MishkaCommerce.webhooks!([load: [:sent, :lost, :took]] ++ scope),
          points: moments(site_id)
        )

      _no_store ->
        assign(socket, store?: false)
    end
  end

  defp moments(site_id) do
    on =
      for plugin <- Installed.all(),
          part <- plugin.parts,
          part.started and Plugins.on?(part.module, site_id),
          uniq: true,
          do: {part.event, plugin.name}

    by = Enum.group_by(on, &elem(&1, 0), &elem(&1, 1))

    for name <- Events.questions() ++ Events.notices(), Points.now?(name) do
      %{
        name: name,
        sort: Points.sort(name),
        words: Points.words(name),
        by: Map.get(by, name, []),
        now: true
      }
    end
  end

  defp refresh(socket) do
    new_socket = read(socket)
    if new_socket.assigns.store?, do: Paced.tables(Map.values(@tables))
    new_socket
  end

  @impl true
  def handle_event("only", %{"option" => only}, socket) when only in ~w(all lost),
    do: {:noreply, assign(socket, :only, only)}

  def handle_event("sample", %{"event" => event}, %{assigns: %{site_id: "" <> _id}} = socket) do
    if event in Outward.all() do
      body = %{
        title: event,
        sub: Outward.label(event),
        text: json(Body.sample(event, socket.assigns.site_id)),
        note: gettext("Made-up values. What a store sends has its own.")
      }

      new_socket = socket |> assign(:body, body) |> Windows.open(@windows.body, :drawer)
      {:noreply, new_socket}
    else
      {:noreply, socket}
    end
  end

  def handle_event("once_close", _params, socket) do
    new_socket = socket |> Windows.close(@windows.once) |> assign(:once, nil)
    {:noreply, new_socket}
  end

  def handle_event("key_revoke_now", %{"id" => id}, socket) do
    {:noreply,
     done(
       socket,
       &MishkaCommerce.api_key(id, &1),
       &MishkaCommerce.revoke_api_key/2,
       gettext("The key is revoked. It opens nothing from now on.")
     )}
  end

  def handle_event("hook_remove_now", %{"id" => id}, socket) do
    {:noreply,
     done(
       socket,
       &MishkaCommerce.webhook(id, &1),
       &MishkaCommerce.remove_webhook/2,
       gettext("The webhook is removed. Nothing is sent there any more.")
     )}
  end

  def handle_event("hook_renew_now", %{"id" => id}, socket) do
    scope = Reader.opts(socket.assigns.current_user)

    with {:ok, hook} <- MishkaCommerce.webhook(id, scope),
         {:ok, hook} <- MishkaCommerce.renew_webhook_secret(hook, scope) do
      new_socket = socket |> refresh() |> show_once(secret(hook))
      {:noreply, new_socket}
    else
      {:error, error} -> {:noreply, failed(socket, error)}
    end
  end

  def handle_event("commerce_part", %{"key" => key} = params, socket),
    do: {:noreply, Slots.handle(Events.developers_tools(), key, socket, params)}

  @impl true
  def handle_info({:store_picked, site_id}, socket),
    do: {:noreply, StorePick.keep(socket, site_id, @path)}

  def handle_info({:form_saved, :create, %ApiKey{} = key}, socket) do
    once = %{sort: :key, name: key.name, text: key.__metadata__[:plaintext_api_key]}
    new_socket = socket |> refresh() |> show_once(once)
    {:noreply, new_socket}
  end

  def handle_info({:form_saved, :create, %Webhook{} = hook}, socket) do
    new_socket = socket |> refresh() |> show_once(secret(hook))
    {:noreply, new_socket}
  end

  def handle_info({:form_saved, :update, %Webhook{}}, socket) do
    new_socket = socket |> refresh() |> Toast.push(:ok, gettext("The events are saved."))
    {:noreply, new_socket}
  end

  def handle_info({:row_action, "key_revoke", %{"id" => id}}, socket) do
    {:noreply,
     asked(socket, &MishkaCommerce.api_key(id, &1), "key_revoke_now", fn key ->
       [
         title: gettext("Revoke the key {$name}?", name: key.name),
         body:
           gettext(
             "What uses it is shut out at once: an app, a till or a script stops working until it has a new key. This cannot be taken back."
           ),
         confirm_label: gettext("Revoke")
       ]
     end)}
  end

  def handle_info({:row_action, "hook_renew", %{"id" => id}}, socket) do
    {:noreply,
     asked(socket, &MishkaCommerce.webhook(id, &1), "hook_renew_now", fn hook ->
       [
         tone: :warn,
         title: gettext("Make a new secret for {$host}?", host: HookWords.host(hook)),
         body:
           gettext(
             "The new one is shown once. For a day each call is signed with both, so put it into the other system within that day."
           ),
         confirm_label: gettext("Make a new secret")
       ]
     end)}
  end

  def handle_info({:row_action, "hook_remove", %{"id" => id}}, socket) do
    {:noreply,
     asked(socket, &MishkaCommerce.webhook(id, &1), "hook_remove_now", fn hook ->
       [
         title: gettext("Remove the webhook to {$host}?", host: HookWords.host(hook)),
         body:
           gettext(
             "Nothing is sent there any more, and its secret is forgotten. Its deliveries stay in the list for 30 days. This cannot be taken back."
           ),
         confirm_label: gettext("Remove")
       ]
     end)}
  end

  def handle_info({:row_action, "hook_switch", %{"id" => id, "on" => on?}}, socket),
    do: {:noreply, switch(socket, id, on? == true)}

  def handle_info({:toast_undo, {:hook, id, on?}}, socket),
    do: {:noreply, switch(socket, id, on?)}

  def handle_info({:row_action, "hook_test", %{"id" => id}}, socket) do
    case MishkaCommerce.test_webhook(id, Reader.opts(socket.assigns.current_user)) do
      {:ok, _delivery} ->
        said = gettext("A test is on its way. Its answer shows in the deliveries.")
        new_socket = socket |> refresh() |> Toast.push(:ok, said)
        {:noreply, new_socket}

      {:error, error} ->
        {:noreply, failed(socket, error)}
    end
  end

  def handle_info({:row_action, "delivery_again", %{"id" => id}}, socket) do
    {:noreply,
     done(
       socket,
       &MishkaCommerce.webhook_delivery(id, &1),
       &MishkaCommerce.send_webhook_again/2,
       gettext("It is sent again. Its answer shows in the list.")
     )}
  end

  def handle_info({:row_action, "delivery_body", %{"id" => id}}, socket) do
    case MishkaCommerce.webhook_delivery(id, Reader.opts(socket.assigns.current_user)) do
      {:ok, delivery} ->
        body = %{
          title: delivery.event,
          sub: gettext("What this call says"),
          text: json(Body.of(delivery)),
          note:
            if(delivery.test,
              do: gettext("Made-up values, since it is a test."),
              else: gettext("The record as it is now. A call reads it as it leaves.")
            )
        }

        new_socket = socket |> assign(:body, body) |> Windows.open(@windows.body, :drawer)
        {:noreply, new_socket}

      {:error, error} ->
        {:noreply, failed(socket, error)}
    end
  end

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp secret(hook) do
    %{sort: :secret, name: HookWords.host(hook), text: hook.__metadata__[:plaintext_secret]}
  end

  defp show_once(socket, %{text: nil}), do: socket

  defp show_once(socket, once),
    do: socket |> assign(:once, once) |> Windows.open(@windows.once)

  defp switch(socket, id, on?) do
    scope = Reader.opts(socket.assigns.current_user)

    with {:ok, hook} <- MishkaCommerce.webhook(id, scope),
         {:ok, hook} <- MishkaCommerce.switch_webhook(hook, on?, scope) do
      socket
      |> refresh()
      |> Toast.push(:ok, turned(on?, HookWords.host(hook)), undo: {:hook, id, not on?})
    else
      {:error, error} -> failed(socket, error)
    end
  end

  defp turned(true, host), do: gettext("Events go to {$host} from now on.", host: host)

  defp turned(false, host),
    do: gettext("Nothing is sent to {$host} now, and nothing of meanwhile later.", host: host)

  defp asked(socket, read, run, question) do
    case read.(Reader.opts(socket.assigns.current_user)) do
      {:ok, record} ->
        Ask.ask(socket, Keyword.merge([tone: :danger], question.(record)), nil, run, %{
          "id" => record.id
        })

      {:error, error} ->
        failed(socket, error)
    end
  end

  defp done(socket, read, change, said) do
    scope = Reader.opts(socket.assigns.current_user)

    with {:ok, record} <- read.(scope), {:ok, _changed} <- change.(record, scope) do
      socket |> refresh() |> Toast.push(:ok, said)
    else
      {:error, error} -> failed(socket, error)
    end
  end

  defp failed(socket, error),
    do: socket |> refresh() |> Toast.push(:error, Refusal.sentence(error))

  defp json(body), do: Jason.encode!(body, pretty: true)

  defp live(keys), do: Enum.filter(keys, & &1.live)
  defp listening(hooks), do: Enum.filter(hooks, & &1.on)

  defp said(%{store?: true} = assigns) do
    gettext("{$keys} and {$hooks} connect {$store} with other systems.",
      keys: keys_said(length(live(assigns.keys))),
      hooks: hooks_said(length(listening(assigns.hooks))),
      store: assigns.site_name
    )
  end

  defp said(_no_store), do: gettext("The keys and the webhooks of a store.")

  defp keys_said(count) do
    gettext(".input {$count :number}\n.match $count\none {{{$count} key}}\n* {{{$count} keys}}",
      count: count
    )
  end

  defp hooks_said(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} webhook}}\n* {{{$count} webhooks}}",
      count: count
    )
  end

  defp stats(%{keys: keys, hooks: hooks}) do
    sent = Enum.sum_by(hooks, & &1.sent)
    lost = Enum.sum_by(hooks, & &1.lost)
    stale = keys |> live() |> Enum.count(&KeyCells.stale?/1)

    [
      %{
        label: gettext("Keys that open the store"),
        value: Localized.number(length(live(keys))),
        note:
          if(stale > 0,
            do: gettext("{$keys} not used for a month", keys: keys_said(stale)),
            else: gettext("each does only what it was given")
          ),
        icon: "key",
        tone: if(stale > 0, do: :warn, else: :info),
        testid: "commerce-developers-stat-keys"
      },
      %{
        label: gettext("Webhooks on"),
        value: Localized.number(length(listening(hooks))),
        note: gettext("of {$count}", count: length(hooks)),
        icon: "link",
        tone: :mute,
        testid: "commerce-developers-stat-hooks"
      },
      %{
        label: gettext("Calls that arrived, 30 days"),
        value: arrived(sent, lost),
        note: gettext("{$count} sent", count: sent + lost),
        icon: "check",
        tone: :ok,
        testid: "commerce-developers-stat-arrived"
      },
      %{
        label: gettext("Calls that were lost"),
        value: Localized.number(lost),
        note:
          if(lost > 0, do: gettext("send them again below"), else: gettext("none in 30 days")),
        icon: "warn",
        tone: if(lost > 0, do: :bad, else: :ok),
        testid: "commerce-developers-stat-lost"
      }
    ]
  end

  defp arrived(0, 0), do: gettext("None yet")

  defp arrived(sent, lost),
    do: gettext("{$percent}%", percent: Localized.number(round(sent / (sent + lost) * 100)))

  defp only_options do
    [%{value: "all", label: gettext("All")}, %{value: "lost", label: gettext("Failed")}]
  end

  defp steps do
    [
      %{
        title: gettext("Take the body as it came"),
        text: gettext("Before anything reads or changes it.")
      },
      %{
        title: gettext("Sign it with your secret"),
        text:
          gettext(
            "The number after t= in the header x-mishka-signature, a point and the body, exactly as they came. HMAC with SHA-256 and your secret, in small hex letters."
          )
      },
      %{
        title: gettext("Compare"),
        text:
          gettext(
            "It has to be the same as what is after v1=. For a day after a new secret there are two, and one that fits is enough. Refuse a call whose t is older than five minutes."
          )
      }
    ]
  end

  defp catalogue(hooks) do
    listened = hooks |> listening() |> Enum.flat_map(& &1.events) |> Enum.frequencies()

    for event <- Outward.all() do
      %{
        name: event,
        words: Outward.label(event),
        told: Outward.told?(event),
        by: Map.get(listened, event, 0)
      }
    end
  end

  defp heard_by(%{told: false}), do: gettext("Not yet")
  defp heard_by(%{by: 0}), do: gettext("Nobody yet")
  defp heard_by(%{by: count}), do: hooks_said(count)

  defp first(points), do: points |> PointsMap.moments() |> Enum.take(@moments)
end
