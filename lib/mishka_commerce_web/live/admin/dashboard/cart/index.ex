# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.Cart.Index do
  @moduledoc """
  One left cart, `/admin/dashboard/commerce/carts/:id` (#41): how far its buyer came, what is in it with the shelf of now, a guess at why they left, what
  happened since, and what wins it back: a reminder, one with a code, or its link.

  Everything on it is read and written in the store of the cart, for a master on All stores too. A cart of another store and one that is gone are the same
  "not here". An email that was sent cannot be taken back, so each send asks once and has no Undo.

  ## Places

    * `commerce:cart:actions` - a button of the header
    * `commerce:cart:side` - a card of the narrow column, such as a chat with the buyer

  Each part is given the cart as its record.
  """

  use MishkaCmsCore.ExtensionLiveView

  require Ash.Query

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.cart")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, LivePage, RecordPage, Windows}
  alias MishkaCommerce.{Amount, Events}
  alias MishkaCommerce.Carts.{Cart, CodeForm, LeftOne, Reminding}
  alias MishkaCommerce.Helpers.{Bidi, Reader}
  alias MishkaCommerce.Mail.Links
  alias MishkaCommerce.Offers.{Discount, DiscountCode, Kinds}
  alias MishkaCommerceWeb.{Components, Slots, UIAdapter}
  alias MishkaCommerceWeb.Parts.Carts.{List, One}
  alias MishkaCommerceWeb.Parts.Offers.Moves
  alias MishkaCommerceWeb.Parts.Orders.OrderMoves
  alias MishkaCommerceWeb.Shared.{FormWindow, LiveSwitch, Refusal, StoreName}
  alias MishkaGervaz.Toast

  @load [:standing, :lines, :reminders]
  @page_id "commerce-cart-page"
  @code "commerce-cart-code"
  @carts "/admin/dashboard/commerce/carts"
  @most_codes 50

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    new_socket =
      socket
      |> assign(
        page_title: gettext("Cart"),
        id: id,
        page_id: @page_id,
        code_form: @code,
        carts: @carts,
        cart: nil
      )
      |> Ask.attach()
      |> Windows.attach()
      |> FormWindow.attach()
      |> Toast.attach()
      |> LiveSwitch.tables(["carts", "stock"], &found/1)
      |> found()

    {:ok, new_socket}
  end

  defp found(%{assigns: %{current_user: user, id: id}} = socket) do
    with {:ok, id} <- Ecto.UUID.cast(id),
         %Cart{} = cart <- read(id, user) do
      about(socket, cart)
    else
      _not_here -> assign(socket, :cart, nil)
    end
  end

  defp read(id, %{site_id: site_id} = user) do
    Cart
    |> Ash.Query.for_read(Reader.action(site_id, :left, :master_left), %{}, Reader.opts(user))
    |> Ash.Query.filter(id == ^id)
    |> Ash.Query.load(@load)
    |> Ash.read_one!()
  end

  defp about(%{assigns: %{current_user: current}} = socket, %{site_id: site_id} = cart) do
    user = if current.site_id, do: current, else: AdminSite.acting(current, site_id)
    codes = if sends?(cart), do: codes(site_id), else: []

    assign(socket,
      cart: cart,
      user: user,
      left: LeftOne.of(cart),
      customer: Reminding.customer(cart),
      sends?: sends?(cart),
      codes: codes,
      code: %{about: cart.id, store: site_id, codes: codes},
      can: %{
        product: OrderMoves.may?(user, :catalogue),
        customer: OrderMoves.may?(user, :customer)
      },
      store: socket.assigns.all_sites && StoreName.of(site_id)
    )
  end

  defp sends?(%{standing: standing, writes: writes, reminders: reminders}),
    do: standing in [:open, :reminded] and writes and Reminding.by_hand(reminders) != nil

  defp codes(site_id) do
    typed =
      DiscountCode
      |> Ash.Query.filter(is_nil(retired_at) and is_nil(batch))
      |> Ash.Query.limit(1)

    Discount
    |> Ash.Query.filter(state == :on and has_code)
    |> Ash.Query.load(codes: typed)
    |> Ash.Query.sort(inserted_at: :desc)
    |> Ash.Query.limit(@most_codes)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.flat_map(fn discount ->
      for %{code: code} <- discount.codes, do: {"#{code}, #{Kinds.gives(discount)}", code}
    end)
  end

  ## The buttons

  @impl true
  def handle_event(_event, _params, %{assigns: %{cart: nil}} = socket), do: {:noreply, socket}

  def handle_event("ask_remind", _params, %{assigns: %{cart: cart}} = socket) do
    confirm = [
      title: gettext("Send a reminder to {$buyer}?", buyer: called(cart)),
      body:
        gettext(
          "One email with what is in the cart and a link back to it, in the language they shopped in. This cannot be taken back."
        ),
      confirm_label: gettext("Send")
    ]

    {:noreply, Ask.ask(socket, confirm, nil, &remind/1)}
  end

  def handle_event("ask_remove", _params, %{assigns: %{cart: cart}} = socket) do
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

    {:noreply, Ask.ask(socket, confirm, nil, &remove/1)}
  end

  def handle_event("copy_link", _params, %{assigns: %{cart: %{won_at: nil} = cart}} = socket) do
    new_socket =
      socket
      |> Moves.copy(@page_id, Links.cart(cart.link_key, cart.language, cart.site_id))
      |> Toast.push(
        :ok,
        gettext("The link is copied. Whoever opens it finds what is in this cart.")
      )

    {:noreply, new_socket}
  end

  def handle_event("commerce_part", %{"key" => key} = params, socket),
    do: {:noreply, Slots.handle(Events.cart_actions(), key, socket, params)}

  def handle_event(_another, _params, socket), do: {:noreply, found(socket)}

  defp remind(%{assigns: %{cart: cart}} = socket) do
    case MishkaCommerce.remind_cart(cart, nil, as(socket)) do
      {:ok, _reminded} -> socket |> found() |> Toast.push(:ok, went(cart))
      {:error, error} -> socket |> found() |> Toast.push(:error, Refusal.sentence(error))
    end
  end

  defp remove(%{assigns: %{cart: cart}} = socket) do
    case MishkaCommerce.remove_cart(cart, as(socket)) do
      :ok -> push_navigate(socket, to: path(socket, @carts))
      {:error, error} -> socket |> found() |> Toast.push(:error, Refusal.sentence(error))
    end
  end

  defp as(%{assigns: %{user: user, cart: %{site_id: site_id}}}),
    do: [actor: user, tenant: site_id]

  defp called(cart), do: One.called(cart) || gettext("a visitor")
  defp went(cart), do: gettext("A reminder went to {$buyer}.", buyer: called(cart))

  @impl true
  def handle_info(
        {:commerce, "carts", _moment, %{id: id}} = message,
        %{assigns: %{cart: %{id: id}}} = socket
      ),
      do: {:noreply, LivePage.heard_row(socket, message, %{}, &found/1)}

  def handle_info({:commerce, "stock", _moment, _about} = message, socket),
    do: {:noreply, LivePage.heard_row(socket, message, %{}, &found/1)}

  def handle_info(
        {:form_saved, :create, %CodeForm{code: code}},
        %{assigns: %{cart: cart}} = socket
      ) do
    words = gettext("{$code} went to {$buyer} with the cart.", code: code, buyer: called(cart))
    new_socket = socket |> found() |> Toast.push(:ok, words)
    {:noreply, new_socket}
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  ## The words of the page

  defp about_it(%{goods_worth: worth, left_at: left_at, won_at: won_at} = cart) do
    Bidi.dotted([
      worth && Amount.words(worth),
      List.items(cart.units || 0),
      (won_at && gettext("won back {$ago}", ago: Localized.ago(won_at))) ||
        (left_at && gettext("left {$ago}", ago: Localized.ago(left_at)))
    ])
  end

  defp again(%{standing: :reminded}), do: gettext("Send the reminder again")
  defp again(_cart), do: gettext("Send the reminder")

  defp delivery({:free, _nothing}), do: gettext("Free")
  defp delivery({:costs, price}), do: Amount.words(price)

  defp language(nil), do: gettext("Not known")
  defp language(code), do: Localized.language(code)

  defp shelf_pill(line) do
    {tone, words} = One.shelf(line)
    %{tone: tone, label: words}
  end

  defp each(%{unit: %{} = unit, quantity: quantity}),
    do: "#{Localized.number(quantity)} × #{Amount.words(unit)}"

  defp each(%{quantity: quantity}), do: Localized.number(quantity)

  defp step_class(:done), do: "border-[#cfe9dc] bg-[#eef8f3] text-[#14694a]"
  defp step_class(:stopped), do: "border-[#f0ddb4] bg-[#fdf6e6] text-[#7a5410]"
  defp step_class(:ahead), do: "border-[#ecebe6] bg-white text-[#6f6d68]"

  defp step_said(:done), do: gettext("done")
  defp step_said(:stopped), do: gettext("they stopped here")
  defp step_said(:ahead), do: gettext("not reached")
end
