# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Moments do
  @moduledoc """
  When which email goes. It runs in the job of a signal, after the commit of what happened, and looks at the order as it is by then:
  so signals that come twice, late or in another order all lead to the same letters, and `MishkaCommerce.Mail.Letter` keeps each one
  from going twice.

  | Email | Goes when | Once for each |
  |---|---|---|
  | `confirm` | the money lets the order go on | order |
  | `wait` | the buyer pays by themself, by a transfer or at a store, and the seller had not the money as the order was made | order |
  | `payfail` | the payment failed | order |
  | `refund` | more of its money went back | order and amount that went back |
  | `shipped`, `delivered` | it reached the step, unless it is picked up | order |
  | `pickready` | it is packed and will be picked up | order |
  | `paylink` | it was changed and costs more than was paid | change |
  | `welcome` | the first order of a customer is paid | customer |
  | `credit` | a person or a refund gave store credit | line of the credit |
  | `retok`, `retno` | a return is approved, or declined (`MishkaCommerce.Returns.Changes.Moves`) | yes of it, return |
  | `backask`, `backstock` | somebody asked to be told, and the product is back | time they asked |

  What another part of Commerce or a plugin sends goes through `MishkaCommerce.Mail.post/3`.

  A step of an order waits #{60} seconds before it is told, so that a press that is taken back tells nobody.

  An order of long ago that moves again is not confirmed anew: what was paid more than #{3} days ago is no news.
  """

  use Ash.Resource.Actions.Implementation

  require Ash.Query

  alias MishkaCommerce.Buyers.Signals.CreditPosted
  alias MishkaCommerce.Buyers.StoreCredit
  alias MishkaCommerce.Mail
  alias MishkaCommerce.Mail.Amounts
  alias MishkaCommerce.Orders.Helpers.Path
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Orders.Signals.{OrderChanged, OrderMoved}
  alias MishkaCommerce.Pay.Keys
  alias MishkaCommerce.Returns
  alias MishkaCommerce.Stock.BackInStockRequest
  alias MishkaCommerce.Stock.WaitingSignals.{BuyerAsked, BuyerWaited}

  @news_days 3
  @step_waits 60

  @impl true
  def run(%{arguments: %{signal: signal}, tenant: site_id}, _opts, _context) do
    signal
    |> letters(site_id)
    |> Enum.reduce_while(:ok, fn {email, facts}, :ok ->
      case Mail.post(site_id, email, facts) do
        {:ok, _letter} -> {:cont, :ok}
        {:error, error} -> {:halt, {:error, error}}
      end
    end)
  end

  defp letters(%BuyerAsked{request_id: id, at: at}, site_id),
    do: of_request("backask", id, at, site_id)

  defp letters(%BuyerWaited{request_id: id, at: at}, site_id),
    do: of_request("backstock", id, at, site_id)

  defp letters(%CreditPosted{credit_id: id, customer_id: customer_id}, site_id) do
    case Ash.get(StoreCredit, id, tenant: site_id, authorize?: false, not_found_error?: false) do
      {:ok, %{} = line} ->
        if Amounts.added?(line), do: [{"credit", %{once: id, customer_id: customer_id}}], else: []

      _gone ->
        []
    end
  end

  defp letters(%{order_id: id} = signal, site_id) do
    case Ash.get(Order, id, tenant: site_id, authorize?: false, not_found_error?: false) do
      {:ok, %{} = order} -> about(signal, order)
      _gone -> []
    end
  end

  defp about(%OrderChanged{version: version}, order) do
    if order.state != :ended and missing?(order),
      do: [{"paylink", %{once: "#{order.id}:#{version}", order_id: order.id}}],
      else: []
  end

  defp about(%OrderMoved{}, order), do: named(["shipped", "delivered", "pickready"], order)

  defp about(_placed_or_paid, order) do
    refunded = %{once: "#{order.id}:#{Amounts.refund_mark(order)}", order_id: order.id}

    named(["confirm", "wait", "payfail"], order) ++
      if(Amounts.given_back?(order), do: [{"refund", refunded}], else: []) ++
      welcome(order)
  end

  defp named(emails, order) do
    for email <- emails, due?(email, order), do: {email, %{once: order.id, order_id: order.id}}
  end

  @doc "Whether the email `email` is right for the order as it is now. It is asked again as the email leaves."
  @spec due?(String.t(), struct()) :: boolean()
  def due?(_email, %{state: :ended}), do: false
  def due?("confirm", order), do: Path.cleared?(order) and news?(order)

  def due?("wait", %{paid_before: true}), do: false

  def due?("wait", %{payment_state: :awaiting, payment_way: way} = order) when is_binary(way),
    do: missing?(order) and way |> String.split(":") |> hd() |> Keys.by_hand?()

  def due?("payfail", %{payment_state: state}), do: state == :failed

  def due?("shipped", %{stage: stage} = order),
    do: stage == :shipped and sent_out?(order)

  def due?("delivered", %{stage: stage} = order),
    do: stage == :delivered and sent_out?(order)

  def due?("pickready", %{stage: stage} = order), do: stage == :packed and Path.pickup?(order)
  def due?("paylink", order), do: missing?(order)
  def due?(_wait, _order), do: false

  defp missing?(order), do: order |> Path.missing() |> Money.positive?()

  @doc "Whether a letter that waits is still right: only what an order can outgrow is asked."
  @spec still?(String.t(), struct() | nil) :: boolean()
  def still?(email, %{} = order)
      when email in ["confirm", "wait", "payfail", "pickready", "paylink"],
      do: due?(email, order)

  def still?("shipped", %{state: state, stage: stage} = order),
    do: state != :ended and stage in [:shipped, :delivered] and sent_out?(order)

  def still?("delivered", %{} = order), do: due?("delivered", order)
  def still?("retok", %{} = order), do: Returns.approved(order) != nil
  def still?(_told_anyway, _order), do: true

  @doc "The seconds an email waits before it goes: a step of an order can be taken back for a moment."
  @spec wait(String.t()) :: non_neg_integer()
  def wait(email) when email in ["shipped", "delivered", "pickready", "retok"],
    do: @step_waits

  def wait(_now), do: 0

  defp sent_out?(%{delivery: delivery} = order), do: delivery != nil and not Path.pickup?(order)

  defp news?(%{paid_at: paid_at, placed_at: placed_at}),
    do: DateTime.diff(DateTime.utc_now(), paid_at || placed_at, :day) < @news_days

  defp welcome(%{customer_id: nil}), do: []
  defp welcome(%{test: true}), do: []

  defp welcome(%{customer_id: customer_id} = order) do
    if due?("confirm", order) and first?(order),
      do: [{"welcome", %{once: customer_id, order_id: order.id, customer_id: customer_id}}],
      else: []
  end

  defp first?(%{id: id, customer_id: customer_id, placed_at: placed_at, site_id: site_id}) do
    Order
    |> Ash.Query.filter(
      customer_id == ^customer_id and id != ^id and not test and state != :ended and
        placed_at <= ^placed_at
    )
    |> Ash.exists?(tenant: site_id, authorize?: false)
    |> Kernel.not()
  end

  defp of_request(email, id, at, site_id) do
    case Ash.get(BackInStockRequest, id,
           tenant: site_id,
           authorize?: false,
           not_found_error?: false
         ) do
      {:ok, %{email: to, language: language}} ->
        [
          {email,
           %{
             once: "#{id}:#{DateTime.to_unix(at, :microsecond)}",
             request_id: id,
             to: to_string(to),
             language: language
           }}
        ]

      _gone ->
        []
    end
  end
end
