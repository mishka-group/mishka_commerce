# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Heard do
  @moduledoc "What the core's mailer and a provider say of a letter, written into its row."

  require Ash.Query

  alias MishkaCommerce.Mail.Letter
  alias MishkaCommerce.Store.{Mailbox, Mailboxes}

  @doc "How a row of the core's mailer stands, as fields of a letter."
  @spec of(struct()) :: map()
  def of(%{status: :sent, message_id: id}),
    do: %{state: :sent, message_id: id, sent_at: DateTime.utc_now()}

  def of(%{status: :failed, error: error}),
    do: %{state: :failed, reason: :provider, detail: error}

  def of(%{status: :not_configured}), do: %{state: :failed, reason: :not_configured}
  def of(_queued), do: %{}

  @doc "Writes `fields` into the letter."
  @spec write(struct(), map()) :: {:ok, struct()} | {:error, term()}
  def write(%{site_id: site_id} = letter, fields),
    do: Ash.update(letter, fields, action: :system_outcome, tenant: site_id, authorize?: false)

  @doc "Tells the letter of a row of the core's mailer how it went. A row that is no letter's is nobody's."
  @spec of_delivery(String.t(), String.t()) :: :ok
  def of_delivery(delivery_id, site_id) do
    with {:ok, %{} = delivery} <-
           Ash.get(MishkaCmsCore.Mail.Delivery, delivery_id, tenant: site_id, authorize?: false),
         %{state: :handed} = letter <- find([delivery_id: delivery_id], site_id),
         {:ok, _letter} <- write(letter, of(delivery)) do
      :ok
    else
      _not_ours -> :ok
    end
  end

  @doc """
  What a provider heard later of the email it called `message_id`: that it came back (`:bounced`), was opened (`:opened`), or was marked
  as spam (`:complained`), which stops every advert to that address. `:unknown` for an id no letter has.
  """
  @spec of_provider(String.t(), String.t(), :bounced | :opened | :complained) :: :ok | :unknown
  def of_provider(site_id, message_id, what) do
    case find([message_id: message_id], site_id) do
      nil -> :unknown
      letter -> heard(letter, what)
    end
  end

  defp heard(letter, :opened) do
    if letter.opened_at == nil, do: note(letter, %{opened_at: DateTime.utc_now()}), else: :ok
  end

  defp heard(letter, :bounced), do: note(letter, %{state: :bounced, reason: :came_back})

  defp heard(%{to: to, site_id: site_id} = letter, :complained) do
    if to do
      {:ok, :ok} =
        Ash.transact(Mailbox, fn -> to |> Mailboxes.key(site_id) |> Mailboxes.stop(site_id) end)
    end

    note(letter, %{reason: :complained})
  end

  defp note(%{site_id: site_id} = letter, fields) do
    Ash.update!(letter, fields, action: :system_heard, tenant: site_id, authorize?: false)
    :ok
  end

  defp find([{field, value}], site_id) do
    Letter
    |> Ash.Query.filter(^[{field, value}])
    |> Ash.Query.sort(inserted_at: :desc)
    |> Ash.Query.limit(1)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
  end
end
