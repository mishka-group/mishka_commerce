# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Offers.Moves do
  @moduledoc """
  What a press does to a discount on its list and on its page alike: pause, resume, start, duplicate and delete, each with the
  words for the toast and what takes it back.

      case Moves.run("pause", id, user) do
        {:ok, discount, words, opts} -> Toast.push(socket, :ok, words, opts)
        {:error, words} -> Toast.push(socket, :error, words)
      end

  The discount is read again before each, so a press on a page that is behind acts on what is there.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  import Phoenix.LiveView, only: [push_event: 3]

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Offers.Changes.WhatChanged
  alias MishkaCommerceWeb.Parts.Offers.{List, Words}
  alias MishkaCommerceWeb.Shared.Refusal
  alias Phoenix.LiveView.JS

  @load [
    :state,
    :code,
    :batch,
    :batch_count,
    :month_uses,
    :month_sales,
    :month_given,
    :segment_name,
    :for_nothing,
    :for_nobody
  ]

  @type done :: {:ok, struct(), String.t(), keyword()} | {:error, String.t()}

  @doc "The discount as it is now, for who may see it, or nil when it is deleted or was never theirs."
  @spec find(String.t(), map()) :: struct() | nil
  def find(id, user) do
    with {:ok, id} <- Ecto.UUID.cast(id),
         {:ok, %{removed_at: nil} = discount} <- read(id, user) do
      discount
    else
      _gone -> nil
    end
  end

  defp read(id, %{site_id: nil} = master),
    do: MishkaCommerce.master_get_discount(id, actor: master, load: @load)

  defp read(id, %{site_id: site_id} = user),
    do: MishkaCommerce.get_discount(id, actor: user, tenant: site_id, load: @load)

  @doc "Runs `event` on the discount `id`."
  @spec run(String.t(), String.t(), map()) :: done()
  def run(event, id, user) do
    case find(id, user) do
      nil -> {:error, gettext("This discount is gone.")}
      discount -> event |> moved(discount, as(user, discount)) |> told(event, discount, user)
    end
  end

  @doc "Who acts, and in which store: the discount's own, for a master on All stores too."
  @spec as(map(), map()) :: keyword()
  def as(%{site_id: nil} = master, %{site_id: site_id}),
    do: [actor: AdminSite.acting(master, site_id), tenant: site_id]

  def as(user, %{site_id: site_id}), do: [actor: user, tenant: site_id]

  defp moved("pause", discount, opts), do: MishkaCommerce.pause_discount(discount, opts)
  defp moved("resume", discount, opts), do: MishkaCommerce.resume_discount(discount, opts)
  defp moved("start", discount, opts), do: MishkaCommerce.start_discount(discount, opts)
  defp moved("remove", discount, opts), do: MishkaCommerce.remove_discount(discount, opts)

  defp moved("duplicate", %{id: id}, opts),
    do: MishkaCommerce.duplicate_discount(id, opts)

  defp told({:error, error}, _event, _discount, _user), do: {:error, Refusal.sentence(error)}

  defp told({:ok, _removed}, "remove", %{id: id} = before, _user) do
    words = gettext("{$name} is deleted.", name: before.name)
    {:ok, before, words, undo: {:restore, id, before.site_id}}
  end

  defp told({:ok, %{id: id}}, "duplicate", _before, user) do
    copy = find(id, user)
    words = gettext("{$name} is saved as a draft.", name: copy.name)
    {:ok, copy, words, navigate: List.path(id), link_label: gettext("Open the copy")}
  end

  defp told({:ok, %{id: id}}, event, before, user) do
    now = find(id, user)
    {:ok, now, stands(now), undo: undo(event, before, now)}
  end

  defp undo("pause", %{id: id}, _now), do: {:move, id, "resume"}
  defp undo("resume", %{id: id}, _now), do: {:move, id, "pause"}

  defp undo("start", %{id: id} = before, now) do
    facts = [:status, :starts_on]
    {:put_back, id, %{was: Map.take(before, facts), became: Map.take(now, facts)}}
  end

  @scope [:product_ids, :collection_ids, :segment_id]

  @doc """
  The Undo of a save, as the options of its toast. `before` is the discount as it was, or `:lost`. A save that gave one
  something else to be for has none: what it was for is deleted, so nothing is there to put back.
  """
  @spec undo_of(String.t(), WhatChanged.t(), map() | :lost) :: keyword()
  def undo_of(id, %{was: was} = changed, before) do
    lost? = before == :lost or is_binary(Words.gone(before))

    if lost? and Enum.any?(@scope, &is_map_key(was, &1)),
      do: [],
      else: [undo: {:rules, id, changed}]
  end

  @doc """
  Takes a press back: its undo is `{what, id, how}`. The words of the toast, or why it could not be.

  A save and a start know what they changed (`%{was: facts, became: facts}`). They put that back alone, and are refused
  once somebody changed the same since: a colleague's rule stands. What a plugin's kind keeps is compared by its names as
  texts, since a saved row and a read one spell them differently.
  """
  @spec take_back(tuple(), map()) :: :ok | {:error, String.t()}
  def take_back({:move, id, event}, user) do
    with {:ok, _discount, _words, _undo} <- run(event, id, user), do: :ok
  end

  def take_back({:put_back, id, changed}, user),
    do: change(id, changed, user, &MishkaCommerce.put_discount_back/3)

  def take_back({:rules, id, changed}, user),
    do: change(id, changed, user, &MishkaCommerce.update_discount/3)

  def take_back({:restore, id, site_id}, user) do
    opts = as(user, %{site_id: site_id})

    with {:ok, discount} <- MishkaCommerce.get_discount(id, opts),
         {:ok, _back} <- MishkaCommerce.restore_discount(discount, opts) do
      :ok
    else
      {:error, error} -> {:error, Refusal.sentence(error)}
    end
  end

  defp change(id, %{was: was, became: became}, user, change) do
    case find(id, user) do
      nil ->
        {:error, gettext("This discount is gone.")}

      discount ->
        if Enum.all?(became, &stands?(&1, discount)),
          do: discount |> change.(was, as(user, discount)) |> changed(),
          else: {:error, gettext("Somebody changed it since, so it stays as it is now.")}
    end
  end

  defp stands?({:data, saved}, %{data: now}), do: named(saved) == named(now)
  defp stands?({field, saved}, discount), do: Map.get(discount, field) == saved

  defp named(data), do: Map.new(data, fn {name, value} -> {to_string(name), value} end)

  defp changed({:ok, _discount}), do: :ok
  defp changed({:error, error}), do: {:error, Refusal.sentence(error)}

  @doc "How the discount stands at the checkout now, for a toast."
  @spec stands(map()) :: String.t()
  def stands(%{state: :on, automatic: true, name: name}),
    do: gettext("{$name} counts for every cart that fits now.", name: name)

  def stands(%{state: :on} = discount),
    do: gettext("{$code} works at the checkout now.", code: Words.called(discount))

  def stands(%{state: :off, automatic: true, name: name}),
    do: gettext("{$name} is paused. No cart gets it right now.", name: name)

  def stands(%{state: :off} = discount) do
    gettext("{$code} is paused. The checkout says the code does not work right now.",
      code: Words.called(discount)
    )
  end

  def stands(%{state: :scheduled, starts_on: day} = discount) do
    gettext("{$code} starts on {$day}.",
      code: Words.called(discount),
      day: Localized.date(day)
    )
  end

  def stands(%{state: :idle} = discount),
    do: gettext("{$code}: {$why}.", code: Words.called(discount), why: Words.gone(discount))

  def stands(%{state: :draft} = discount),
    do: gettext("{$code} is saved as a draft.", code: Words.called(discount))

  def stands(%{state: :ended} = discount),
    do: gettext("{$code} has ended.", code: Words.called(discount))

  def stands(%{state: :used_up} = discount),
    do: gettext("{$code} was used as often as its limit says.", code: Words.called(discount))

  @doc """
  Puts `text` on the clipboard of who pressed, for a row's button, which reaches the page as a message. `target` is an element
  of the page.
  """
  @spec copy(Phoenix.LiveView.Socket.t(), String.t(), String.t()) :: Phoenix.LiveView.Socket.t()
  def copy(socket, target, text) do
    js = JS.dispatch("mishka:copy", to: "##{target}", detail: %{text: text})
    push_event(socket, "gervaz:exec-js", %{target: target, js: JSON.encode!(js.ops)})
  end
end
