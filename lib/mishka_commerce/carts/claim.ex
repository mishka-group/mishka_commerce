# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Claim do
  @moduledoc """
  A guest who signs in keeps their cart. The CMS hands the key they had to `web:request:visitor_signed_in` on the first request after it
  (`MishkaCmsCore.Runtime.VisitorKey`), maybe more than once, so all of it is one transaction that takes the cart away from the key: the
  second time there is nothing left to do.

  An account with no open cart gets the guest's as it is, with what was opened to pay it. An account that has one gets its lines: of what both
  hold, the greater number, so signing in twice on two devices never doubles a cart. What the buyer had typed and the account's cart has not
  comes along too.

  The row the guest had says so for ever (`was_visitor`), which is how a page that was opened before the sign-in is told that it is old.
  """

  import Ash.Expr, only: [ref: 1]

  require Ash.Query

  alias MishkaCommerce.Carts.{Cart, Limits, Rows}
  alias MishkaCommerce.{Pay, Stock}
  alias MishkaCommerce.Pay.Placing

  @typed [:language, :email, :phone, :note, :agreed_to, :terms_at] ++
           [:ship_to, :delivery_key, :code, :code_id]

  @doc "Moves the carts of the guest whose key hashes to `key` to the account `user_id`."
  @spec run(String.t(), String.t(), String.t()) :: :ok
  def run(site_id, key, user_id) do
    {:ok, ended} =
      Placing.all_or_nothing(Cart, fn ->
        guests = locked(site_id, visitor: key)
        accounts = if guests != [], do: locked(site_id, user_id: user_id), else: []
        {:ok, Enum.flat_map(guests, &moved(&1, Enum.find(accounts, open?()), user_id))}
      end)

    Enum.each(ended, &Pay.cart_changed(site_id, &1.id, Rows.name(&1)))
  end

  defp open?, do: &(&1.state == :open)

  defp locked(site_id, [{field, value}]) do
    Cart
    |> Ash.Query.filter(^ref(field) == ^value and state in [:open, :ordered])
    |> Ash.Query.sort(:id)
    |> Ash.Query.lock(:for_update)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Ash.load!([:lines, :done?], tenant: site_id, authorize?: false)
  end

  defp moved(%{done?: false, state: :open} = guest, %{done?: false} = account, _user_id) do
    :ok = Stock.release(guest.site_id, cart: guest.id)
    :ok = Stock.release(account.site_id, cart: account.id)
    had = Map.new(account.lines, &{&1.variant_id, &1.quantity})

    guest.lines
    |> Enum.filter(&(&1.quantity > Map.get(had, &1.variant_id, 0)))
    |> with_room(had)
    |> Enum.each(&Rows.hold!(account, &1.variant_id, &1.quantity, Map.take(&1, [:name, :price])))

    Enum.each(guest.lines, &Rows.hold!(guest, &1.variant_id, 0, %{}))

    [
      Rows.update!(account, :system_write, typed(guest, account)),
      Rows.update!(guest, :system_end, %{
        state: :moved,
        visitor: nil,
        was_visitor: guest.visitor
      })
    ]
  end

  defp moved(guest, account, user_id) do
    if account && account.done?,
      do: Rows.update!(account, :system_end, %{state: :ordered})

    Rows.update!(guest, :system_hand_over, %{user_id: user_id, was_visitor: guest.visitor})
    []
  end

  defp with_room(lines, had) do
    {known, new} = Enum.split_with(lines, &is_map_key(had, &1.variant_id))
    known ++ Enum.take(new, max(Limits.lines() - map_size(had), 0))
  end

  defp typed(guest, account) do
    guest
    |> Map.take(@typed)
    |> Map.filter(fn {name, value} -> value != nil and Map.fetch!(account, name) == nil end)
  end
end
