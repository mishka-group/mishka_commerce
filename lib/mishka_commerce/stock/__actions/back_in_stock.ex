# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Actions.BackInStock do
  @moduledoc """
  What a visitor's two actions on `MishkaCommerce.Stock.BackInStockRequest` do.

  The page gives who asks in the action's context, from its own session and never from what was sent:

      MishkaCommerce.tell_me_when_back(id, email, %{consent: true},
        tenant: site_id, actor: user, context: %{commerce_visitor: key})

  A caller that gives none shares one count with every other such caller of the store.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Error.Changes.InvalidArgument
  alias MishkaCmsCore.Runtime.States.RateLimitState
  alias MishkaCommerce.Buyers.Helpers
  alias MishkaCommerce.Stock.{BackInStockRequest, Shelf}
  alias MishkaCommerce.Store.{Mailbox, Mailboxes}

  @tables [Mailbox, BackInStockRequest]

  @hour :timer.hours(1)
  @asks 10

  @typep context :: Ash.Resource.Actions.Implementation.Context.t()

  @doc "Keeps the address for a live variant that is sold out and says it tells."
  @spec ask(Ash.ActionInput.t(), context()) :: :ok | {:error, term()}
  def ask(%{arguments: %{consent: false}}, _context),
    do: refuse(:consent, dgettext_noop("errors", "Say yes to one email, so we may write to you."))

  def ask(%{arguments: asked, tenant: site_id} = input, %{actor: actor}) do
    with :ok <- not_too_often(input.context[:commerce_visitor], site_id),
         :ok <- offered(asked.variant_id, site_id),
         {:ok, :ok} <-
           Ash.transact(@tables, fn ->
             asked.email
             |> Mailboxes.open(site_id)
             |> next(asked, owner?(actor, asked.email, site_id), site_id)
           end),
         do: :ok
  end

  defp not_too_often(visitor, site_id) do
    who = :crypto.hash(:sha256, to_string(visitor))

    case RateLimitState.hit({:commerce_back_in_stock, site_id, who}, @hour, @asks) do
      {:allow, _count} -> :ok
      {:deny, _wait} -> refuse(:email, dgettext_noop("errors", "was asked for too often"))
    end
  end

  defp offered(variant_id, site_id) do
    Shelf
    |> Ash.Query.filter(
      id == ^variant_id and active and live and product.sold_out_way == :tell_me and to_sell <= 0
    )
    |> Ash.exists?(tenant: site_id, authorize?: false)
    |> case do
      true -> :ok
      false -> refuse(:variant_id, dgettext_noop("errors", "is not sold out, or is not for sale"))
    end
  end

  # Signed in on this store, or on every store, with this very address confirmed.
  defp owner?(%{email: mine, confirmed_at: %DateTime{}, site_id: home}, email, site_id)
       when home in [nil, site_id],
       do: Helpers.email(mine) == Helpers.email(email)

  defp owner?(_somebody, _email, _site_id), do: false

  # The address is locked by now, so whoever asks beside us, and a stop, comes before all of this or after it.
  defp next(box, asked, true, site_id) do
    :ok = Mailboxes.allow(box)

    if not match?(%{state: :waiting}, known(box, asked)),
      do: keep(:system_wait, box, asked, site_id)

    :ok
  end

  defp next(%{stopped_at: %DateTime{}}, _asked, false, _site_id), do: :ok

  defp next(box, asked, false, site_id) do
    with true <- to_write?(known(box, asked)),
         :ok <- Mailboxes.count(box) do
      keep(:system_ask, box, asked, site_id)
    else
      _enough -> :ok
    end
  end

  defp to_write?(nil), do: true
  defp to_write?(%{state: :waiting}), do: false
  defp to_write?(%{asked_at: at}), do: DateTime.diff(DateTime.utc_now(), at, :hour) >= 24

  defp known(%{id: box_id, site_id: site_id}, %{variant_id: variant_id}) do
    BackInStockRequest
    |> Ash.Query.filter(mailbox_id == ^box_id and variant_id == ^variant_id)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
  end

  defp keep(action, box, asked, site_id) do
    given = asked |> Map.take([:variant_id, :email, :language]) |> Map.put(:mailbox_id, box.id)

    BackInStockRequest
    |> Ash.Changeset.for_create(action, given, tenant: site_id, authorize?: false)
    |> Ash.create!()

    :ok
  end

  @doc "The owner of the key's address agrees to be told. A key nobody has, or a stopped address, answers the same."
  @spec confirm(Ash.ActionInput.t(), context()) :: :ok | {:error, term()}
  def confirm(%{arguments: %{key: key}, tenant: site_id}, _context) do
    asked = Ash.Query.filter(BackInStockRequest, key == ^key)

    with %{mailbox_id: box_id} <- Ash.read_one!(asked, tenant: site_id, authorize?: false),
         {:ok, :ok} <- Ash.transact(@tables, fn -> agree(asked, box_id, site_id) end) do
      :ok
    else
      nil -> :ok
      {:error, error} -> {:error, error}
    end
  end

  defp agree(asked, box_id, site_id) do
    case Mailboxes.lock(box_id, site_id) do
      %{stopped_at: nil} ->
        Ash.bulk_update!(asked, :system_confirm, %{},
          tenant: site_id,
          authorize?: false,
          strategy: :atomic,
          return_records?: true,
          notify?: true
        )

        :ok

      _stopped_or_gone ->
        :ok
    end
  end

  defp refuse(field, message),
    do: {:error, InvalidArgument.exception(field: field, message: message)}
end
