# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Rows do
  @moduledoc """
  The rows of a cart, for `MishkaCommerce.Carts` alone: whose is whose, one at a time, and what a change of it ends.

  Every write runs in one transaction with the row of the cart locked first, so two tabs come one after the other and both see what the
  other did. A write that changes what the buyer would pay for gives back the units a checkout held, and ends what was opened to pay the
  cart as it was. The provider is told after the transaction.
  """

  require Ash.Query

  alias MishkaCommerce.Carts.{Cart, CartLine, Who}
  alias MishkaCommerce.{Pay, Stock}
  alias MishkaCommerce.Pay.Placing

  @typedoc "What a press makes of the locked cart: what to write on it, nothing at all, or a sentence that stops it."
  @type done :: {:write, map()} | :touched | :same | {:refuse, term()}

  @doc "The open cart of this person with its lines, or nil. One that was paid meanwhile is none."
  @spec open(Who.t() | nil) :: Cart.t() | nil
  def open(nil), do: nil

  def open(%Who{} = who) do
    case who |> of(:open) |> Ash.Query.load([:lines, :done?]) |> one(who) do
      %{done?: true} -> nil
      cart -> cart
    end
  end

  @doc "How many units the open cart of this person holds, in one query."
  @spec units(Who.t() | nil) :: non_neg_integer()
  def units(nil), do: 0

  def units(%Who{site_id: site_id} = who) do
    ids = who |> of(:open) |> Ash.Query.filter(not done?)

    CartLine
    |> Ash.Query.filter(cart_id in ^cart_ids(ids, who))
    |> Ash.sum!(:quantity, tenant: site_id, authorize?: false)
    |> Kernel.||(0)
  end

  defp cart_ids(query, who) do
    query
    |> Ash.Query.select([:id])
    |> Ash.read!(tenant: who.site_id, authorize?: false)
    |> Enum.map(& &1.id)
  end

  @doc "The cart this person paid last, or nil, with its order when that is written already."
  @spec done(Who.t() | nil) :: Cart.t() | nil
  def done(nil), do: nil

  def done(%Who{} = who) do
    who
    |> of([:open, :ordered])
    |> Ash.Query.filter(done?)
    |> Ash.Query.sort(updated_at: :desc)
    |> Ash.Query.limit(1)
    |> Ash.Query.load(:order)
    |> one(who)
  end

  @doc "Whether the cart `id` of this person is paid, or its money on its way."
  @spec done(Who.t(), String.t()) :: boolean()
  def done(%{site_id: site_id}, id) do
    Cart
    |> Ash.Query.filter(id == ^id and done?)
    |> Ash.exists?(tenant: site_id, authorize?: false)
  end

  @doc "The cart as it is now with its row locked, in the transaction of the caller."
  @spec lock!(Cart.t()) :: Cart.t()
  def lock!(%{id: id} = cart) do
    Cart
    |> Ash.Query.filter(id == ^id)
    |> Ash.Query.lock(:for_update)
    |> Ash.read_one!(system(cart))
    |> Ash.load!([:lines, :done?], system(cart))
  end

  defp of(who, states) do
    Cart |> Ash.Query.filter(state in ^List.wrap(states)) |> whose(who)
  end

  defp whose(query, %Who{user: %{id: id}}), do: Ash.Query.filter(query, user_id == ^id)
  defp whose(query, %Who{key: key}), do: Ash.Query.filter(query, visitor == ^key)

  defp one(query, %{site_id: site_id}),
    do: Ash.read_one!(query, tenant: site_id, authorize?: false)

  @doc "Whether the page is of a guest who signed in since: its cart is the account's now."
  @spec old_page?(Who.t()) :: boolean()
  def old_page?(%Who{user: nil, key: key, site_id: site_id}) do
    Cart
    |> Ash.Query.filter(was_visitor == ^key)
    |> Ash.exists?(tenant: site_id, authorize?: false)
  end

  def old_page?(_signed_in), do: false

  @doc """
  Runs `fun` with the open cart of this person locked, made when there is none, and writes what it answers. `:old_page` when their cart is an
  account's by now.
  """
  @spec press(Who.t(), (Cart.t() -> done())) ::
          {:ok, Cart.t()} | {:refuse, term()} | {:error, :old_page | term()}
  def press(%Who{site_id: site_id} = who, fun) do
    done =
      Placing.all_or_nothing(Cart, fn ->
        if old_page?(who), do: {:error, :old_page}, else: who |> locked() |> pressed(fun)
      end)

    with {:ok, {cart, ended?}} <- done do
      if ended?, do: :ok = Pay.cart_changed(site_id, cart.id, name(cart))
      {:ok, cart}
    end
  end

  @doc "What names the cart as it is now, for an attempt to pay it."
  @spec name(Cart.t()) :: String.t()
  def name(%{version: version}), do: Integer.to_string(version)

  defp pressed(cart, fun) do
    case fun.(cart) do
      {:write, typed} -> {:ok, changed(cart, typed)}
      :touched -> {:ok, changed(cart, %{})}
      :same -> {:ok, {cart, false}}
      {:refuse, sentence} -> {:refuse, sentence}
    end
  end

  defp changed(%{attempt: attempt, site_id: site_id, id: id} = cart, typed) do
    paying? = attempt > 0
    if paying?, do: :ok = Stock.release(site_id, cart: id)
    {update!(cart, :system_write, typed), paying?}
  end

  defp locked(who) do
    cart = who |> opened() |> Ash.load!([:lines, :done?], system(who))

    if cart.done? do
      update!(cart, :system_end, %{state: :ordered})
      locked(who)
    else
      cart
    end
  end

  defp opened(%{user: %{id: id}} = who),
    do: create!(:system_open_account, %{user_id: id, language: who.visitor.language}, who)

  defp opened(%{key: key} = who),
    do: create!(:system_open, %{visitor: key, language: who.visitor.language}, who)

  defp create!(action, facts, who),
    do: Ash.create!(Cart, facts, [action: action] ++ system(who))

  defp system(%{site_id: site_id}), do: [tenant: site_id, authorize?: false]

  @doc "Runs a `system_` update of a cart."
  @spec update!(Cart.t(), atom(), map()) :: Cart.t()
  def update!(cart, action, facts) do
    cart
    |> Ash.Changeset.for_update(action, facts, system(cart))
    |> Ash.update!()
  end

  @doc "Makes the locked cart hold `quantity` of a variant, and none with zero. `about` is what it is called and costs as it is put in."
  @spec hold!(Cart.t(), String.t(), non_neg_integer(), map()) :: :ok
  def hold!(%{lines: lines} = cart, variant_id, 0, _about) do
    for line <- lines, line.variant_id == variant_id, do: Ash.destroy!(line, system(cart))
    :ok
  end

  def hold!(cart, variant_id, quantity, about) do
    facts =
      Map.merge(about, %{cart_id: cart.id, variant_id: variant_id, quantity: quantity})

    Ash.create!(CartLine, facts, system(cart))
    :ok
  end
end
