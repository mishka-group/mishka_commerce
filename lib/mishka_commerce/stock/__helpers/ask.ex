# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Helpers.Ask do
  @moduledoc """
  What a visitor's three actions on `MishkaCommerce.Stock.BackInStockRequest` do.

  The page gives who asks in the action's context, from its own session and never from what was sent:

      MishkaCommerce.tell_me_when_back(id, email, %{consent: true},
        tenant: site_id, actor: user, context: %{commerce_visitor: key})

  A caller that gives none shares one count with every other such caller of the store.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Error.Changes.InvalidArgument
  alias MishkaCmsCore.Runtime.States.RateLimitState
  alias MishkaCommerce.Stock.{BackInStockRequest, Shelf}

  @hour :timer.hours(1)
  @asks 10
  @emails_a_day 3

  @typep context :: Ash.Resource.Actions.Implementation.Context.t()

  @doc "Keeps the address for a live variant that is sold out and says it tells."
  @spec ask(Ash.ActionInput.t(), context()) :: :ok | {:error, term()}
  def ask(%{arguments: %{consent: false}}, _context),
    do: refuse(:consent, dgettext_noop("errors", "Say yes to one email, so we may write to you."))

  def ask(%{arguments: asked, tenant: site_id} = input, %{actor: actor}) do
    with :ok <- not_too_often(input.context[:commerce_visitor], site_id),
         :ok <- offered(asked.variant_id, site_id),
         do: asked |> kept(site_id) |> next(owner?(actor, asked.email, site_id), site_id)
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

  defp kept(asked, site_id) do
    given = Map.take(asked, [:variant_id, :email, :language])

    BackInStockRequest
    |> Ash.Changeset.for_create(:system_write, given, tenant: site_id, authorize?: false)
    |> Ash.create!()
  end

  # Signed in on this store, or on every store, with this very address confirmed.
  defp owner?(%{email: mine, confirmed_at: %DateTime{}, site_id: home}, email, site_id)
       when home in [nil, site_id],
       do: to_string(mine) == String.downcase(to_string(email))

  defp owner?(_somebody, _email, _site_id), do: false

  defp next(%{id: id}, true, site_id),
    do: BackInStockRequest |> Ash.Query.filter(id == ^id) |> move(:system_confirm, site_id)

  defp next(%{id: id, email: email}, false, site_id) do
    case silent?(email, site_id) do
      true ->
        :ok

      false ->
        BackInStockRequest |> Ash.Query.filter(id == ^id) |> move(:system_write_to, site_id)
    end
  end

  # The owner's last word was a stop, or the address was written to enough for today.
  defp silent?(email, site_id) do
    rows =
      BackInStockRequest
      |> Ash.Query.filter(email == ^email)
      |> Ash.Query.select([:state, :asked_at, :decided_at])
      |> Ash.read!(tenant: site_id, authorize?: false)

    day_ago = DateTime.add(DateTime.utc_now(), -1, :day)
    recent = Enum.count(rows, &(&1.asked_at && DateTime.after?(&1.asked_at, day_ago)))
    recent >= @emails_a_day or stopped?(Enum.filter(rows, & &1.decided_at))
  end

  defp stopped?([]), do: false
  defp stopped?(decided), do: Enum.max_by(decided, & &1.decided_at, DateTime).state == :stopped

  @doc "The owner of the key's address agrees to be told. A key nobody has answers the same."
  @spec confirm(Ash.ActionInput.t(), context()) :: :ok
  def confirm(%{arguments: %{key: key}, tenant: site_id}, _context),
    do: BackInStockRequest |> Ash.Query.filter(key == ^key) |> move(:system_confirm, site_id)

  @doc "Stops every request of the key's address in the store. A key nobody has answers the same."
  @spec stop(Ash.ActionInput.t(), context()) :: :ok
  def stop(%{arguments: %{key: key}, tenant: site_id}, _context) do
    BackInStockRequest
    |> Ash.Query.filter(key == ^key)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> case do
      nil ->
        :ok

      %{email: email} ->
        BackInStockRequest
        |> Ash.Query.filter(email == ^email)
        |> move(:system_stop, site_id)
    end
  end

  defp move(query, action, site_id) do
    Ash.bulk_update!(query, action, %{},
      tenant: site_id,
      authorize?: false,
      strategy: :atomic,
      return_records?: true,
      notify?: true
    )

    :ok
  end

  defp refuse(field, message),
    do: {:error, InvalidArgument.exception(field: field, message: message)}
end
