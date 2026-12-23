# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Opening do
  @moduledoc """
  Opens an attempt to pay for `MishkaCommerce.Pay.checkout/2`: its terms are written, then the provider is asked
  outside a transaction, then the state moves. Whatever happened meanwhile (the cart changed, the payment came
  before the answer, another press) is found by the move, and what was opened too late is closed at the provider.

  All that was ever asked for one sale is locked together: by the cart it came from, or by the order itself. A switch
  of the store that turned meanwhile does not change what was asked. Two presses of one attempt at once are answered
  with the same page, and the page the second one opened is closed, unless it is the one that was paid.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.{Checkout, Figures, Moves, Settling, Tenant, Tending}

  require Ash.Query

  @doc """
  Writes the terms of an attempt. The older ones of its cart that can still be paid are ended. The same attempt with
  the same terms is the row there is.
  """
  @spec terms(String.t(), map()) :: {:ok, Checkout.t()} | {:error, String.t()}
  def terms(site_id, terms) do
    site_id |> Moves.cart(terms.cart_id, &attempted(site_id, terms, &1)) |> begun()
  end

  @doc """
  Writes the terms of an attempt that pays an order there already is, for what it still owes. One like it that can
  still be paid is the one; any other of the order is ended.
  """
  @spec order_terms(String.t(), map(), map()) :: {:ok, Checkout.t()} | {:error, String.t()}
  def order_terms(site_id, %{id: order_id} = order, terms) do
    group = group(site_id, order_id)

    site_id
    |> Moves.cart(group, &for_order(site_id, order, Map.put(terms, :cart_id, group), &1))
    |> begun()
  end

  defp group(site_id, order_id) do
    Checkout
    |> Ash.Query.filter(order_id == ^order_id or for_order_id == ^order_id)
    |> Ash.Query.limit(1)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> case do
      nil -> order_id
      %{cart_id: cart_id} -> cart_id
    end
  end

  defp for_order(site_id, %{id: order_id, total: total}, terms, attempts) do
    %{to_ask: owed} = Figures.of(site_id, order_id, total, terms.key_set)
    terms = Map.merge(terms, %{for_order_id: order_id, total: owed, cart_version: "order"})
    open = Enum.filter(attempts, &Moves.payable?/1)
    same = Enum.find(open, &same?(&1, Map.delete(terms, :hold)))

    cond do
      Enum.any?(attempts, & &1.ended_order_id) -> {:error, Pay.cancelled()}
      Money.zero?(owed) -> {:error, gettext("There is nothing to pay.")}
      Enum.any?(open, &Settling.money_on?/1) -> {:error, on_its_way()}
      same != nil -> {:ok, same}
      true -> {:new, written(site_id, Map.put(terms, :attempt, next(attempts)), attempts), open}
    end
  end

  defp next(attempts),
    do: attempts |> Enum.map(& &1.attempt) |> Enum.max(fn -> 0 end) |> Kernel.+(1)

  defp begun({:ok, {:new, checkout, ended}}) do
    Enum.each(ended, &Tending.close/1)
    {:ok, checkout}
  end

  defp begun({:ok, kept_or_refused}), do: kept_or_refused
  defp begun(:not_written), do: {:error, changed()}

  defp attempted(site_id, terms, attempts) do
    same = Enum.find(attempts, &(&1.attempt == terms.attempt))

    cond do
      Enum.any?(attempts, & &1.order_id) -> {:error, ordered()}
      same != nil -> again(same, terms)
      Enum.any?(attempts, &(&1.attempt > terms.attempt)) -> {:error, changed()}
      Enum.any?(attempts, &paid?/1) -> {:error, on_its_way()}
      true -> {:new, written(site_id, terms, attempts), attempts}
    end
  end

  defp paid?(attempt), do: Moves.payable?(attempt) and Settling.money_on?(attempt)

  defp written(site_id, terms, attempts) do
    :ok = Settling.supersede(attempts)
    Ash.create!(Checkout, terms, action: :system_write, tenant: site_id, authorize?: false)
  end

  defp again(same, terms) do
    if Moves.payable?(same) and same?(same, Map.drop(terms, [:hold, :snapshot])),
      do: {:ok, same},
      else: {:error, changed()}
  end

  defp same?(attempt, terms) do
    {total, others} = Map.pop!(terms, :total)
    Amount.same?(attempt.total, total) and Map.take(attempt, Map.keys(others)) == others
  end

  @doc "The cart is not what it was: ends the attempts of another version, but for one that has its money."
  @spec cart_changed(String.t(), String.t(), String.t()) :: :ok
  def cart_changed(site_id, cart_id, version) do
    ends(site_id, cart_id, &(&1.for_order_id == nil and &1.cart_version != version))
  end

  @doc "The order costs something else now: ends what was opened to pay it, when it asks for more or less than is owed."
  @spec order_changed(String.t(), %{
          :id => String.t(),
          :total => Money.t(),
          optional(atom()) => any()
        }) :: :ok
  def order_changed(site_id, %{id: order_id, total: total}) do
    ends(site_id, group(site_id, order_id), fn attempt ->
      attempt.for_order_id == order_id and
        not Amount.same?(
          Figures.of(site_id, order_id, total, attempt.key_set).to_ask,
          attempt.total
        )
    end)
  end

  defp ends(site_id, cart_id, old?) do
    {:ok, ended} =
      Moves.cart(site_id, cart_id, fn attempts ->
        old =
          Enum.filter(attempts, fn attempt ->
            Moves.payable?(attempt) and old?.(attempt) and not Settling.money_on?(attempt)
          end)

        :ok = Settling.supersede(old)
        old
      end)

    Enum.each(ended, &Tending.close/1)
  end

  @doc "Asks the provider for the page of `checkout` with `attrs`, or reads the one it has."
  @spec open(Checkout.t(), map()) ::
          {:ok, %{url: String.t() | nil, checkout: Checkout.t()}} | {:error, String.t()}
  def open(%Checkout{checkout_id: "" <> _} = checkout, _attrs), do: reopen(checkout)

  def open(%Checkout{} = checkout, attrs) do
    if Money.zero?(checkout.total), do: free(checkout), else: asked(checkout, attrs)
  end

  defp free(checkout) do
    case Moves.move(checkout, :open, %{}, from: [:opening]) do
      {:ok, open} -> {:ok, %{url: nil, checkout: open}}
      {:lost, %{state: :open} = open} -> {:ok, %{url: nil, checkout: open}}
      {:lost, _ended} -> {:error, changed()}
    end
  end

  defp asked(checkout, attrs) do
    asked = Pay.span(:checkout, checkout, fn -> MishkaPay.checkout(attrs) end)

    with {:ok, %{id: page, url: url}} <- Pay.worded(asked) do
      case Moves.move(checkout, :open, %{checkout_id: page}) do
        {:ok, open} -> {:ok, %{url: url, checkout: open}}
        {:lost, now} -> late(now, page, url)
      end
    end
  end

  defp late(%{state: :open, checkout_id: page} = now, page, url),
    do: {:ok, %{url: url, checkout: now}}

  defp late(%{checkout_id: kept} = now, page, _url) do
    if page != kept, do: :ok = Moves.close_later(now, page)
    :ok = Tending.close(now)

    case now do
      %{state: :open} -> reopen(now)
      %{order_id: "" <> _} -> {:error, ordered()}
      _ended -> {:error, changed()}
    end
  end

  defp reopen(checkout) do
    tenant = Tenant.name(checkout.site_id, checkout.key_set)

    case checkout.provider
         |> MishkaPay.fetch_checkout(checkout.checkout_id, tenant)
         |> Pay.worded() do
      {:ok, %{status: :complete, payment_id: "" <> _}} when not checkout.by_hand ->
        {:ok, _now} = Tending.refresh(checkout)
        {:error, on_its_way()}

      {:ok, %{status: :expired}} ->
        {:ok, _now} = Tending.refresh(checkout)
        {:error, changed()}

      {:ok, %{url: "" <> _ = url}} ->
        {:ok, %{url: url, checkout: checkout}}

      {:ok, _no_page} ->
        {:error, changed()}

      {:error, sentence} ->
        {:error, sentence}
    end
  end

  defp ordered, do: gettext("This cart is ordered already.")
  defp on_its_way, do: gettext("Your payment is on its way to the store. Wait a moment.")

  defp changed,
    do: gettext("This checkout has changed. Go back to your cart and try again.")
end
