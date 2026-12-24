# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Back do
  @moduledoc """
  The link back to a left cart, from a reminder or as a person of the store copied it. The buyer finds the same goods, on whatever device
  they open it, with the code of the reminder on the cart.

  On the device, or in the account, the cart is of, it is that very cart. Anywhere else its goods are put into the cart of who came, the
  greater number where both have a thing, and the left cart stays as it is. So nobody takes a cart away by opening a link: not a
  mail program that looks at every link, not a friend it was sent on to. And nothing the buyer typed comes along: no email, no name, no address.
  """

  require Ash.Query

  alias MishkaCommerce.Carts
  alias MishkaCommerce.Carts.{Cart, CartReminder, Limits, Reminding, Rows, Who}

  @doc "Gives the cart behind `key` to `who`. `:gone` when it is an order by now, or not there any more."
  @spec open(String.t(), Who.t()) :: :ok | :gone | :too_many
  def open(key, %Who{site_id: site_id} = who) do
    with :ok <- Limits.press(who),
         {%{state: :open, done?: false, won_at: nil, lines: [_ | _]} = cart, code} <-
           found(key, site_id),
         :ok <- given(cart, who) do
      if code, do: Carts.code(who, %{"code" => code})
      :ok
    else
      :too_many -> :too_many
      _over -> :gone
    end
  end

  defp found(key, site_id) do
    scope = [tenant: site_id, authorize?: false]

    case CartReminder |> Ash.Query.filter(key == ^key) |> Ash.read_one!(scope) do
      nil ->
        cart = Cart |> Ash.Query.filter(link_key == ^key) |> Ash.read_one!(scope)
        {cart && Reminding.of(cart.id, site_id), nil}

      %{cart_id: id, code: code} = reminder ->
        opened(reminder, scope)
        {Reminding.of(id, site_id), code}
    end
  end

  defp opened(%{opened_at: nil} = reminder, scope),
    do: Ash.update!(reminder, %{}, [action: :system_opened] ++ scope)

  defp opened(_again, _scope), do: :ok

  defp given(cart, who) do
    if theirs?(cart, who) do
      :ok
    else
      case Rows.press(who, &filled(&1, cart)) do
        {:ok, _filled} -> :ok
        _refused -> :gone
      end
    end
  end

  defp theirs?(%{user_id: "" <> id}, %{user: %{id: id}}), do: true
  defp theirs?(%{user_id: nil, visitor: "" <> key}, %{user: nil, key: key}), do: true
  defp theirs?(_cart, _who), do: false

  defp filled(mine, cart) do
    had = Map.new(mine.lines, &{&1.variant_id, &1.quantity})
    {known, new} = Enum.split_with(cart.lines, &is_map_key(had, &1.variant_id))
    more = known ++ Enum.take(new, max(Limits.lines() - map_size(had), 0))

    for line <- more, line.quantity > Map.get(had, line.variant_id, 0) do
      Rows.hold!(mine, line.variant_id, line.quantity, Map.take(line, [:name, :price]))
    end

    {:write, %{from_cart_id: cart.id}}
  end
end
