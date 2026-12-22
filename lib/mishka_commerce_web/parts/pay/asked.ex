# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Pay.Asked do
  @moduledoc """
  What a person presses on more than one of the pages of money: a switch of the settings, a way to pay offered or not, a
  provider connected again, a payment accepted or given back. Each runs as the person who pressed, says in a toast what
  happened, and ends in the page's own `refresh`.

  A switch, an offer and a move have an Undo in their toast. Its press reaches the page as
  `{:toast_undo, {:pay, change}}`, which hands `change` to `take_back/3`: it takes back that change alone, and leaves what
  somebody changed again since.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Settings, as: Definitions
  alias MishkaCmsCoreWeb.Live.Admin.Ask
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Pay.{Area, WayInfo, WayRow}
  alias MishkaCommerce.Settings
  alias MishkaCommerceWeb.Parts.Pay.Words
  alias MishkaCommerceWeb.Shared.Refusal
  alias MishkaGervaz.Toast
  alias MishkaPay.Provider
  alias Phoenix.LiveView.Socket

  @typedoc "The page's own read."
  @type refresh :: (Socket.t() -> Socket.t())

  @doc "The words of the settings of money, by their keys: `%{title:, help:}`."
  @spec rules() :: %{String.t() => %{title: String.t(), help: String.t()}}
  def rules do
    Map.new(Area.settings(), fn %{key: key} = setting ->
      {key,
       %{title: Definitions.text(setting.label), help: Definitions.text(setting.description)}}
    end)
  end

  @doc "Turns the setting `key` over."
  @spec flip(Socket.t(), String.t(), refresh()) :: Socket.t()
  def flip(%{assigns: %{site_id: site_id, current_user: actor}} = socket, key, refresh) do
    on? = not Settings.get(key, site_id)

    case Settings.put(actor, key, on?, site_id) do
      {:ok, _saved} ->
        said = [what: rules()[key].title]

        sentence =
          if on?,
            do: gettext("{$what}: on now.", said),
            else: gettext("{$what}: off now.", said)

        socket |> refresh.() |> Toast.push(:ok, sentence, undo: {:pay, {:setting, key, on?}})

      {:error, error} ->
        Toast.push(socket, :error, Refusal.sentence(error))
    end
  end

  @doc "Offers the way `id` at the checkout, or no longer does."
  @spec offer(Socket.t(), String.t(), boolean(), refresh()) :: Socket.t()
  def offer(socket, id, on?, refresh) do
    scope = Reader.opts(socket.assigns.current_user)

    with {:ok, way} <- MishkaCommerce.pay_way(id, scope),
         {:ok, way} <- offered(way, on?, scope) do
      socket
      |> refresh.()
      |> Toast.push(:ok, offered_said(name(way), on?), undo: {:pay, {:offer, id, on?}})
    else
      {:error, error} -> socket |> refresh.() |> Toast.push(:error, Refusal.sentence(error))
    end
  end

  @doc "Puts the way `id` at the place `to` of the page's `ways`, counted from 0."
  @spec move(Socket.t(), String.t(), non_neg_integer(), refresh()) :: Socket.t()
  def move(%{assigns: %{ways: ways}} = socket, id, to, refresh) do
    from = place(ways, id)

    case moved(socket, id, to) do
      {:ok, way} ->
        undo = [undo: {:pay, {:place, id, from, to}}]
        socket |> refresh.() |> Toast.push(:ok, moved_said(name(way), from, to), undo)

      {:error, error} ->
        socket |> refresh.() |> Toast.push(:error, Refusal.sentence(error))
    end
  end

  defp moved(socket, id, to) do
    scope = Reader.opts(socket.assigns.current_user)

    with {:ok, way} <- MishkaCommerce.pay_way(id, scope),
         do: MishkaCommerce.move_pay_way(way, to, scope)
  end

  defp place(ways, id), do: Enum.find_index(ways, &(&1.id == id))

  defp moved_said(name, from, to) when is_integer(from) and to > from,
    do: gettext("{$way} moved down.", way: name)

  defp moved_said(name, _from, _to), do: gettext("{$way} moved up.", way: name)

  @doc "Takes one change back, unless somebody changed the same thing since."
  @spec take_back(Socket.t(), tuple(), refresh()) :: Socket.t()
  def take_back(socket, change, refresh) do
    current = refresh.(socket)

    case back(change, current) do
      {:ok, _as_it_was} ->
        current |> refresh.() |> Toast.push(:info, gettext("It is as it was before."))

      :changed ->
        Toast.push(current, :warn, gettext("Somebody changed this since, so it stays."))

      {:error, error} ->
        Toast.push(current, :error, Refusal.sentence(error))
    end
  end

  defp back({:setting, key, on?}, %{assigns: %{site_id: site_id, current_user: actor}}) do
    if Settings.get(key, site_id) == on?,
      do: Settings.put(actor, key, not on?, site_id),
      else: :changed
  end

  defp back({:offer, id, on?}, socket) do
    scope = Reader.opts(socket.assigns.current_user)

    with {:ok, way} <- MishkaCommerce.pay_way(id, scope),
         do: if(way.offered == on?, do: offered(way, not on?, scope), else: :changed)
  end

  defp back({:place, id, from, to}, %{assigns: %{ways: ways}} = socket) do
    if place(ways, id) == to, do: moved(socket, id, from), else: :changed
  end

  defp offered(way, true, scope), do: MishkaCommerce.offer_pay_way(way, scope)
  defp offered(way, _off, scope), do: MishkaCommerce.withhold_pay_way(way, scope)

  defp name(way) do
    case WayInfo.of(way, nil) do
      %{label: label} -> label
      nil -> Provider.label_of(way.provider)
    end
  end

  defp offered_said(name, true), do: gettext("{$way} is offered at the checkout.", way: name)

  defp offered_said(name, _off),
    do: gettext("{$way} is no longer offered at the checkout.", way: name)

  @doc "Takes new payments through a provider the store was connected with before."
  @spec reconnect(Socket.t(), String.t(), refresh()) :: Socket.t()
  def reconnect(socket, provider, refresh) do
    scope = Reader.opts(socket.assigns.current_user)

    with {:ok, %{} = connection} <- MishkaCommerce.pay_connection(provider, scope),
         {:ok, connection} <- MishkaCommerce.reconnect_provider(connection, scope) do
      said = connected(connection, socket.assigns.site_name)
      socket |> refresh.() |> Toast.push(:ok, said)
    else
      {:ok, nil} -> refresh.(socket)
      {:error, error} -> socket |> refresh.() |> Toast.push(:error, Refusal.sentence(error))
    end
  end

  @doc "What is said once a provider is connected. The mode is in it, so nobody takes a test for the real thing."
  @spec connected(struct(), String.t()) :: String.t()
  def connected(%{provider: provider, mode: :test}, store),
    do:
      gettext("{$provider} is connected for {$store} in test mode.",
        provider: Provider.label_of(provider),
        store: store
      )

  def connected(%{provider: provider}, store),
    do:
      gettext("{$provider} is connected for {$store}.",
        provider: Provider.label_of(provider),
        store: store
      )

  @doc "Asks before a payment is accepted or given back. `run` is the page's event for the yes."
  @spec payment(Socket.t(), String.t(), String.t(), :accept | :give_back) :: Socket.t()
  def payment(socket, id, run, what) do
    case MishkaCommerce.payment(id, Reader.opts(socket.assigns.current_user)) do
      {:ok, payment} -> Ask.ask(socket, question(what, payment), nil, run, %{"id" => id})
      {:error, error} -> Toast.push(socket, :error, Refusal.sentence(error))
    end
  end

  defp question(:accept, payment) do
    [
      title: gettext("Accept {$amount}?", amount: Words.amount(payment)),
      body:
        gettext(
          "{$why} An order is made of exactly what the buyer paid for, as if it had come in the usual way.",
          why: Words.needs(payment.needs)
        ),
      confirm_label: gettext("Accept and make the order")
    ]
  end

  defp question(:give_back, payment) do
    [
      title: gettext("Give {$amount} back?", amount: Words.amount(payment)),
      body:
        gettext(
          "{$why} All of it goes back the way the buyer paid, and no order is made of it. This cannot be taken back.",
          why: Words.needs(payment.needs)
        ),
      tone: :danger,
      confirm_label: gettext("Give it back")
    ]
  end

  @doc "How many of the ways of `rows` a buyer sees now."
  @spec offered_count([WayRow.t()]) :: non_neg_integer()
  def offered_count(rows), do: Enum.count(rows, &(&1.offered and &1.open))
end
