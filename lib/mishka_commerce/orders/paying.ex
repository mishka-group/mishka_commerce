# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Paying do
  @moduledoc """
  Has an order that is there already paid: with a link its buyer opens, or by a way a person of the store settles by hand. Both
  ask for what is still owed and no more (`MishkaCommerce.Pay.checkout_order/3`). Nothing here runs inside a transaction.

      {:ok, %{url: url}} = Paying.link(order, "stripe:card", back)
      {:ok, order} = Paying.by_hand(order, "offline:bank_transfer")
      {:ok, order} = Paying.came(order, tenant: site_id, actor: bookkeeper)
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Orders.{GivingBack, Order}
  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.Trouble

  @doc "The ways of the store that can pay `order` now: `:by_hand`, or `:link` for one a buyer pays on a page."
  @spec ways(struct(), :by_hand | :link) :: [struct()]
  def ways(%{site_id: site_id} = order, kind) do
    site_id
    |> Pay.ways(%{total: order.total, delivery: order.delivery})
    |> Enum.filter(&(&1.by_hand == (kind == :by_hand) and &1.key_set == keys(order)))
  end

  defp keys(%{test: true}), do: :test
  defp keys(_real), do: :live

  @doc "Opens a page of the provider where the buyer pays what is owed. `back` is where they come back to."
  @spec link(struct(), String.t(), String.t()) ::
          {:ok, %{url: String.t(), checkout: struct()}} | {:error, String.t()}
  def link(order, way, back), do: asked(order, way, back)

  @doc "Says that a person takes the money by the way `way`, later: the order waits for it."
  @spec by_hand(struct(), String.t()) :: {:ok, struct()} | {:error, String.t()}
  def by_hand(%{id: id, site_id: site_id} = order, way) do
    with {:ok, %{checkout: checkout}} <- asked(order, way, "https://localhost/", true),
         {:ok, _read} <- Pay.refresh(checkout),
         :done <- Pay.place_order(checkout) do
      Ash.get(Order, id, tenant: site_id, authorize?: false)
    else
      {:error, sentence} -> {:error, sentence}
      {:refused, sentence} -> {:error, sentence}
      :later -> {:error, gettext("The payment is not written yet. Try again in a moment.")}
    end
  end

  defp asked(%{id: id, site_id: site_id} = order, way, back, by_seller? \\ false) do
    known = %{
      way: way,
      success_url: back,
      cancel_url: back,
      email: order.email && to_string(order.email),
      customer_name: order.customer_name,
      language: order.language,
      delivery: order.delivery,
      by_seller: by_seller?
    }

    Pay.checkout_order(
      site_id,
      %{id: id, total: order.total, test: order.test, state: order.state},
      known
    )
  end

  @doc "The payment of the order a person still settles by hand, or nil."
  @spec waiting(struct()) :: struct() | nil
  def waiting(order) do
    order
    |> GivingBack.payments()
    |> Enum.find(&(&1.status == :pending and MishkaCommerce.Pay.Keys.by_hand?(&1.provider)))
  end

  @doc "Takes back that `payment` is waited for by hand, for an order that costs something else now."
  @spec no_longer(struct(), struct() | nil) :: {:ok, struct()} | {:error, term()}
  def no_longer(%{site_id: site_id} = payment, actor) do
    opts = [action: :cancel, tenant: site_id, actor: actor, authorize?: false]

    with {:ok, payment} <- Ash.update(payment, %{}, opts) do
      _heard = Pay.Driving.drive(payment)
      put_away(payment)
    end
  end

  @doc "Says of money a person let go on purpose that nobody has to look at it."
  @spec put_away(struct()) :: {:ok, struct()} | {:error, term()}
  def put_away(%{id: id, site_id: site_id}) do
    case Ash.get!(Pay.Payment, id, tenant: site_id, authorize?: false) do
      %{needs: :money_gone} = gone ->
        Ash.update(gone, %{}, action: :put_away, tenant: site_id, authorize?: false)

      now ->
        {:ok, now}
    end
  end

  @doc "A person says that the money waited for by hand came, all of it. Only who works on payments may."
  @spec came(struct(), keyword()) :: {:ok, struct()} | {:error, term()}
  def came(%{id: id, site_id: site_id} = order, opts) do
    with %{} = payment <- waiting(order),
         {:ok, payment} <- Ash.update(payment, %{}, [action: :mark_paid] ++ opts) do
      _counted = Pay.Driving.drive(payment)
      Ash.get(Order, id, tenant: site_id, authorize?: false)
    else
      nil -> {:error, gettext("No money is waited for on this order.")}
      {:error, error} -> {:error, not_taken(error)}
    end
  end

  defp not_taken(%Ash.Error.Forbidden{} = refused), do: refused

  defp not_taken(error) do
    case Trouble.of(error) do
      passes when passes in [:busy, :no_answer] ->
        Trouble.sentence(passes)

      _not_in_the_book ->
        gettext(
          "Nothing was changed: the store's book does not have this payment as one it waits for, so it cannot be marked as paid here. If you have the money, cancel this order and make it again under New order, as paid already."
        )
    end
  end
end
