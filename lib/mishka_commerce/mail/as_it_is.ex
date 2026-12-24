# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.AsItIs do
  @moduledoc """
  Gives an email the text that is true of its order as it leaves. Some of Commerce's own emails promise what comes next, and by the time they go it may be done: an order
  that was packed and handed over within the minute is not being packed now. Such a kind has a text for each of these cases beside its usual one (`instead` of
  `MishkaCommerce.Mail.Kind`), and here is said which case it is, from the parcels of the order and from how its money went back.

  A text the store wrote itself stays as it is: it is the store's word.
  """

  alias MishkaCommerce.Delivery.Follow
  alias MishkaCommerce.Delivery.Helpers.Parcels
  alias MishkaCommerce.Mail.Kind
  alias MishkaCommerce.Orders.GivingBack
  alias MishkaCommerce.Orders.Helpers.Path
  alias MishkaCommerce.Pay.{GoingBack, Keys}
  alias MishkaCommerce.Returns

  @doc "The email with the text that fits `order` now."
  @spec kind(Kind.t(), struct() | nil) :: Kind.t()
  def kind(%{instead: instead} = kind, order) when order == nil or instead == %{}, do: kind

  def kind(%{key: key, instead: instead} = kind, order),
    do: %{kind | text: Map.get(instead, now(key, order), kind.text)}

  defp now("confirm", %{lines: lines} = order) do
    cond do
      Path.handed?(order) -> :has_it
      not Parcels.sent?(lines) -> :nothing_to_send
      true -> sent(order, order.id |> Follow.parcels(order.site_id) |> Parcels.there())
    end
  end

  defp now("refund", order) do
    if order |> GivingBack.payments() |> last_back() |> by_hand?(), do: :by_hand
  end

  defp now("retok", order) do
    case Returns.approved(order) do
      %{way_back: "label", label_url: "" <> _} -> nil
      %{way_back: "label"} -> :no_label
      %{way_back: "shop"} -> :shop
      %{way_back: "keep"} -> :keep
      _of_a_plugin -> :another_way
    end
  end

  defp now(_another, _order), do: nil

  defp sent(order, parcels) do
    fetched? = Path.pickup?(order)
    left? = Enum.any?(parcels, &(&1.state != :packed))

    case {Parcels.step(order.lines, parcels), left?} do
      {"delivered", _left?} -> :has_it
      {"shipped", _left?} -> :on_its_way
      {_some_waits, true} -> :a_part_left
      {"packed", _left?} -> if fetched?, do: :ready, else: :packed
      {_not_packed, _left?} -> if fetched?, do: :packing_to_fetch
    end
  end

  defp last_back(payments) do
    payments
    |> Enum.filter(&(&1.amount_refunded != nil and Decimal.positive?(&1.amount_refunded)))
    |> Enum.max_by(&when_back/1, fn -> nil end)
  end

  defp when_back(payment),
    do: payment |> GoingBack.refunds() |> Enum.map(&(&1.at || "")) |> Enum.max(fn -> "" end)

  defp by_hand?(nil), do: false
  defp by_hand?(%{provider: provider}), do: Keys.by_hand?(provider)
end
