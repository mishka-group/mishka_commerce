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
    :segment_name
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
  @spec as(map(), struct()) :: keyword()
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
    {:ok, now, stands(now), undo: undo(event, before)}
  end

  defp undo("pause", %{id: id}), do: {:move, id, "resume"}
  defp undo("resume", %{id: id}), do: {:move, id, "pause"}

  defp undo("start", %{id: id, status: status, starts_on: day}),
    do: {:put_back, id, %{status: status, starts_on: day}}

  @doc "Takes a press back: its undo is `{what, id, how}`. The words of the toast, or why it could not be."
  @spec take_back(tuple(), map()) :: :ok | {:error, String.t()}
  def take_back({:move, id, event}, user) do
    with {:ok, _discount, _words, _undo} <- run(event, id, user), do: :ok
  end

  def take_back({:put_back, id, facts}, user),
    do: change(id, user, &MishkaCommerce.put_discount_back(&1, facts, &2))

  def take_back({:rules, id, facts}, user),
    do: change(id, user, &MishkaCommerce.update_discount(&1, facts, &2))

  def take_back({:restore, id, site_id}, user) do
    opts = as(user, %{site_id: site_id})

    with {:ok, discount} <- MishkaCommerce.get_discount(id, opts),
         {:ok, _back} <- MishkaCommerce.restore_discount(discount, opts) do
      :ok
    else
      {:error, error} -> {:error, Refusal.sentence(error)}
    end
  end

  defp change(id, user, change) do
    case find(id, user) do
      nil -> {:error, gettext("This discount is gone.")}
      discount -> discount |> change.(as(user, discount)) |> changed()
    end
  end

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
    push_event(socket, "gervaz:exec-js", %{target: target, js: Jason.encode!(js.ops)})
  end
end
