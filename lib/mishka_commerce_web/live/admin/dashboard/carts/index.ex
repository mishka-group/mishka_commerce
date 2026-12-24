# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Carts.Index do
  @moduledoc """
  The carts buyers left, `/admin/dashboard/commerce/carts`: what they are worth, where their buyers stopped, the rule of the reminders and what they won
  back. The list is `MishkaCommerce.Carts.Fragments.LeftList`, the rule `MishkaCommerce.Carts.Recovery`.

  A master on All stores sees the carts of every store, with the money in US dollars, and reads there that each store has a rule of its own.

  An email that was sent cannot be taken back, so each send asks once and has no Undo.
  """

  use MishkaCmsCore.ExtensionLiveView

  require Ash.Query

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.carts")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.Ask
  alias MishkaCommerce.{Amount, Events, Settings}
  alias MishkaCommerce.Buyers.Segments
  alias MishkaCommerce.Carts.{Cart, LeftFigures, Recovery}
  alias MishkaCommerce.Mail.{Links, Templates}
  alias MishkaCommerceWeb.{Components, Slots, UIAdapter}
  alias MishkaCommerceWeb.Parts.Carts.List
  alias MishkaCommerceWeb.Parts.Offers.Moves
  alias MishkaCommerceWeb.Shared.{LiveSwitch, Refusal, SavedViews, StoreName}
  alias MishkaGervaz.Table.Web.Live
  alias MishkaGervaz.Toast

  @list "commerce-left-carts"
  @page_id "commerce-carts-page"
  @at_once 200
  @emails ["cart1", "cart2", "cart3"]

  @impl true
  def mount(_params, _session, %{assigns: %{current_user: user}} = socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Abandoned carts"),
        store: StoreName.of(user.site_id),
        list: @list,
        page_id: @page_id
      )
      |> Ask.attach()
      |> Toast.attach()
      |> SavedViews.attach(
        page: "carts",
        all: gettext("Every cart"),
        never: ["q"],
        ready: [
          %{
            name: gettext("Stopped at payment, no reminder yet"),
            filters: %{"state" => "open", "stage" => "payment"},
            note: gettext("The warmest carts.")
          },
          %{
            name: gettext("Reminded, stopped at payment"),
            filters: %{"state" => "reminded", "stage" => "payment"},
            note: gettext("They got an email and did not come back yet.")
          }
        ]
      )
      |> LiveSwitch.tables(["carts", "orders", "store", "emails"], &numbers/1)
      |> numbers()

    {:ok, new_socket}
  end

  defp numbers(%{assigns: %{current_user: %{site_id: site_id} = user}} = socket) do
    assign(socket,
      numbers: LeftFigures.of(user),
      steps: if(site_id, do: Recovery.steps(site_id), else: []),
      left_after: site_id && Recovery.left_after(site_id),
      segment: site_id && Recovery.last_segment(site_id),
      segments: Segments.names(site_id)
    )
  end

  ## The rule

  @impl true
  def handle_event("switch", %{"email" => email}, %{assigns: %{steps: [_ | _] = steps}} = socket)
      when email in @emails do
    step = Enum.find(steps, &(&1.email == email))
    on? = not step.switched?

    new_socket =
      case Templates.switch(email, on?, as(socket)) do
        {:ok, _template} -> socket |> numbers() |> Toast.push(:ok, switched(step, on?))
        {:error, error} -> Toast.push(socket, :error, Refusal.sentence(error))
      end

    {:noreply, new_socket}
  end

  def handle_event("first_after", %{"option" => hours}, %{assigns: %{steps: [_ | _]}} = socket)
      when hours in ["1", "4", "24"] do
    words =
      gettext("The first reminder goes {$time} after a cart is left, in this store.",
        time: hours_words(String.to_integer(hours))
      )

    put(socket, Recovery.keys().first_after, String.to_integer(hours), words)
  end

  def handle_event("segment", %{"option" => id}, %{assigns: %{segments: segments}} = socket) do
    if id == "" or Enum.any?(segments, fn {_name, known} -> known == id end),
      do:
        put(socket, Recovery.keys().last_segment, id, gettext("Who gets the last one is saved.")),
      else: {:noreply, socket}
  end

  def handle_event("remind_all", _params, %{assigns: %{numbers: %{waiting: count}}} = socket)
      when count > 0 do
    confirm = [
      title: gettext("Send {$count} reminders?", count: min(count, @at_once)),
      body:
        gettext(
          "Each buyer gets one email with what is in their cart and a link back to it, in the language they shopped in. Buyers who did not agree to emails are skipped. This cannot be taken back."
        ),
      confirm_label: gettext("Send")
    ]

    {:noreply, Ask.ask(socket, confirm, nil, &remind_all/1)}
  end

  def handle_event(_event, _params, socket), do: {:noreply, socket}

  defp put(%{assigns: %{current_user: user}} = socket, key, value, words) do
    new_socket =
      case Settings.put(user, key, value, user.site_id) do
        {:ok, _saved} -> socket |> numbers() |> Toast.push(:ok, words)
        {:error, error} -> Toast.push(socket, :error, Refusal.sentence(error))
      end

    {:noreply, new_socket}
  end

  defp as(%{assigns: %{current_user: %{site_id: site_id} = user}}),
    do: [actor: user, tenant: site_id]

  defp as(%{assigns: %{current_user: user}}, %{site_id: site_id}),
    do: [actor: AdminSite.acting(user, site_id), tenant: site_id]

  ## Reminders

  defp remind_all(%{assigns: %{current_user: user}} = socket) do
    sent =
      user
      |> waiting()
      |> Enum.count(
        &match?({:ok, _reminded}, MishkaCommerce.remind_cart(&1, nil, as(socket, &1)))
      )

    words =
      gettext(
        ".input {$count :number}\n.match $count\n0 {{No reminder could be sent.}}\none {{{$count} reminder sent.}}\n* {{{$count} reminders sent.}}",
        count: sent
      )

    Phoenix.LiveView.send_update(Live, id: @list, gervaz_refresh: true)
    socket |> numbers() |> Toast.push(if(sent > 0, do: :ok, else: :warn), words)
  end

  defp waiting(%{site_id: site_id} = user) do
    {action, scope} =
      if site_id,
        do: {:left, [actor: user, tenant: site_id]},
        else: {:master_left, [actor: user]}

    Cart
    |> Ash.Query.for_read(action, %{}, scope)
    |> Ash.Query.filter(standing == :open)
    |> Ash.Query.sort(left_at: :desc)
    |> Ash.Query.limit(@at_once)
    |> Ash.read!()
  end

  defp find(id, %{site_id: nil} = master), do: one(:master_left, id, actor: master)
  defp find(id, %{site_id: site_id} = user), do: one(:left, id, actor: user, tenant: site_id)

  defp one(action, id, scope) do
    case Ecto.UUID.cast(id) do
      {:ok, id} ->
        Cart
        |> Ash.Query.for_read(action, %{}, scope)
        |> Ash.Query.filter(id == ^id)
        |> Ash.read_one!()

      :error ->
        nil
    end
  end

  defp remind(socket, cart) do
    case MishkaCommerce.remind_cart(cart, nil, as(socket, cart)) do
      {:ok, _reminded} ->
        words = gettext("A reminder went to {$buyer}.", buyer: called(cart))
        touched(socket, cart, :ok, words)

      {:error, error} ->
        touched(socket, cart, :error, Refusal.sentence(error))
    end
  end

  defp remove(socket, cart) do
    case MishkaCommerce.remove_cart(cart, as(socket, cart)) do
      :ok -> touched(socket, cart, :ok, gettext("The cart is deleted."))
      {:error, error} -> touched(socket, cart, :error, Refusal.sentence(error))
    end
  end

  defp touched(socket, %{id: id}, tone, words) do
    Live.touch(@list, [id])
    socket |> numbers() |> Toast.push(tone, words)
  end

  defp called(%{name: "" <> name}) when name != "", do: name
  defp called(%{email: "" <> email}), do: email
  defp called(_hidden), do: gettext("the buyer")

  @impl true
  def handle_info({:commerce, _area, _moment, _about} = message, socket),
    do: {:noreply, LiveSwitch.heard_line(socket, message, @list, &numbers/1)}

  def handle_info({:row_action, event, %{"id" => id}}, socket)
      when event in ["remind", "remove", "copy_link"] do
    case find(id, socket.assigns.current_user) do
      nil -> {:noreply, Toast.push(socket, :error, gettext("This cart is gone."))}
      cart -> {:noreply, asked(event, socket, cart)}
    end
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  defp asked("remind", socket, cart) do
    confirm = [
      title: gettext("Send a reminder to {$buyer}?", buyer: called(cart)),
      body:
        gettext(
          "One email with what is in the cart and a link back to it, in the language they shopped in. This cannot be taken back."
        ),
      confirm_label: gettext("Send")
    ]

    Ask.ask(socket, confirm, nil, &remind(&1, cart))
  end

  defp asked("remove", socket, cart) do
    confirm = [
      title: gettext("Delete this cart?"),
      body:
        gettext(
          "The cart of {$buyer} and the email in it are removed. No reminder goes out any more. This cannot be taken back.",
          buyer: called(cart)
        ),
      tone: :danger,
      confirm_label: gettext("Delete")
    ]

    Ask.ask(socket, confirm, nil, &remove(&1, cart))
  end

  defp asked("copy_link", socket, %{link_key: key, language: language, site_id: site_id}) do
    socket
    |> Moves.copy(@page_id, Links.cart(key, language, site_id))
    |> Toast.push(
      :ok,
      gettext("The link is copied. Whoever opens it finds what is in this cart.")
    )
  end

  ## The words of the page

  defp tiles(numbers) do
    [
      %{
        label: gettext("Open carts now"),
        value: Amount.words(numbers.worth),
        note: in_carts(numbers.open),
        icon: "cart",
        tone: :warn,
        testid: "commerce-carts-tile-open"
      },
      %{
        label: gettext("Left in 30 days"),
        value: Localized.number(numbers.left),
        note:
          gettext("{$share} of the carts that got this far",
            share: share(numbers.left, numbers.left + numbers.orders)
          ),
        icon: "clock",
        tone: :mute,
        testid: "commerce-carts-tile-left"
      },
      %{
        label: gettext("Got a reminder"),
        value: Localized.number(numbers.reminded),
        note: gettext("the rest gave no email or no yes"),
        icon: "mail",
        tone: :info,
        testid: "commerce-carts-tile-reminded"
      },
      %{
        label: gettext("Won back"),
        value: Localized.number(numbers.won),
        note: gettext("{$money} in sales", money: Amount.words(numbers.sales)),
        icon: "check",
        tone: :ok,
        testid: "commerce-carts-tile-won"
      }
    ]
  end

  defp in_carts(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{in {$count} cart}}\n* {{in {$count} carts}}",
      count: count
    )
  end

  defp share(_part, 0), do: Localized.number(0, format: :percent)
  defp share(part, whole), do: Localized.number(part / whole, format: :percent)

  defp stops(%{stages: stages, left: left}) do
    for {stage, tone, hint} <- [
          {:cart, :mute, gettext("Most were only looking. A reminder helps little here.")},
          {:contact, :blue, gettext("They began to type and went away.")},
          {:delivery, :warn,
           gettext("Saw the delivery and left. Free delivery from an amount helps most here.")},
          {:payment, :info, gettext("Typed the address and did not pay. The warmest carts.")}
        ],
        do: %{
          stage: stage,
          label: List.stage_words(stage),
          count: stages[stage],
          share: share(stages[stage], left),
          tone: tone,
          hint: hint
        }
  end

  defp idle_words(minutes) do
    gettext(
      ".input {$count :number}\n.match $count\none {{A cart counts as left after {$count} minute without a step.}}\n* {{A cart counts as left after {$count} minutes without a step.}}",
      count: minutes
    )
  end

  defp remind_words(0), do: gettext("Nobody to remind")

  defp remind_words(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{Remind {$count} buyer}}\n* {{Remind {$count} buyers}}",
      count: min(count, @at_once)
    )
  end

  defp step_title(%{after: hours}), do: gettext("After {$time}", time: hours_words(hours))

  defp hours_words(hours) when rem(hours, 24) == 0 do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} day}}\n* {{{$count} days}}",
      count: div(hours, 24)
    )
  end

  defp hours_words(hours) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} hour}}\n* {{{$count} hours}}",
      count: hours
    )
  end

  defp step_help(%{nth: 1}), do: gettext("A plain reminder with the cart.")

  defp step_help(%{nth: 2, code: "" <> code}) when code != "",
    do: gettext("A second one, with the code {$code} while it works.", code: code)

  defp step_help(%{nth: 2}), do: gettext("A second one, with no code.")

  defp step_help(%{nth: 3}),
    do: gettext("A last one, only for the buyers of one segment, so the others are left alone.")

  defp switched(step, true),
    do:
      gettext("The reminder after {$time} is on now, in this store.",
        time: hours_words(step.after)
      )

  defp switched(step, false),
    do:
      gettext("The reminder after {$time} is off now, in this store.",
        time: hours_words(step.after)
      )

  defp segments(names) do
    [
      %{value: "", label: gettext("Nobody yet")}
      | for({name, id} <- names, do: %{value: id, label: name})
    ]
  end

  defp stop_line(steps) do
    case Enum.count(steps, & &1.on?) do
      0 -> gettext("No reminder goes out by itself now. You can still send one by hand.")
      1 -> gettext("One reminder goes out, then it stops.")
      2 -> gettext("It stops after two.")
      _three -> gettext("It stops after two, and after three for the segment.")
    end
  end
end
