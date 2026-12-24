# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.GivingBack do
  @moduledoc """
  Gives the buyer of an order money back, and cancels an order whose buyer has paid. A person of the store does both, through
  the domain (`MishkaCommerce.give_order_money_back/3`, `MishkaCommerce.cancel_and_refund_order/2`).

  The money of an order may be on more than one payment. It goes back from the newest first, through `MishkaCommerce.Pay.refund/3`,
  and what is only held on a card is let go (`MishkaCommerce.Pay.let_go/1`). Each part has a reference made of the press and the
  payment, so the same press again gives nothing back twice, and goes on where a provider that did not answer stopped it.

  An order is cancelled only once all of it is on its way back. When a provider refuses, the order stays as it is, the answer says
  what went back and what did not, and the same button tries the rest. Nothing here runs inside a transaction: providers are asked.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.{Amount, Events, Pay, PluginRun}
  alias MishkaCommerce.Orders.{Counting, Facts, Order, Paying}
  alias MishkaCommerce.Pay.{Figures, Payment}
  alias MishkaCommerce.Resources.Changes.Ask

  @doc "What of the money of `order` can still go back, all its payments together."
  @spec left(struct()) :: Money.t()
  def left(order), do: order |> payments() |> Enum.map(&Figures.left/1) |> together(order)

  @doc "What of it is only held on a card, and is let go when the order is canceled."
  @spec held(struct()) :: Money.t()
  def held(order) do
    held = for %{status: :authorized} = payment <- payments(order), do: Pay.amount(payment)
    together(held, order)
  end

  defp together(amounts, %{total: %{currency: currency}}),
    do: Amount.total(amounts, currency)

  @doc """
  The money of `order` a person has to look at, the oldest first: what came after it was canceled, and what it had and is
  gone. Money it has is never of these, whatever its mark says.
  """
  @spec needing(struct()) :: [Payment.t()]
  def needing(%{id: id, site_id: site_id}) do
    Payment
    |> Ash.Query.filter(
      (order_id == ^id and needs == :money_gone) or
        (is_nil(order_id) and late_order_id == ^id and not is_nil(needs))
    )
    |> Ash.Query.sort(needs_since: :asc)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  @doc """
  Gives `amount` of the order back, or all that is left when it is nil, and counts the money of the order again before it answers. `press` names the press, `by` who does it, `note` why.
  """
  @spec give(struct(), Money.t() | nil, %{
          press: String.t(),
          by: String.t() | nil,
          note: String.t() | nil
        }) :: {:ok, Money.t()} | {:error, String.t() | Exception.t()}
  def give(order, amount, about) do
    left = left(order)
    amount = amount || left

    with :ok <- fits(amount, left),
         :ok <- allowed(order, amount) do
      answer = sent(order, amount, about)
      counted = Counting.count(order.id, order.site_id)
      told(answer, counted)
      answer
    end
  end

  defp fits(amount, left) do
    cond do
      Money.zero?(left) ->
        {:error, gettext("Nothing is left to give back.")}

      not Money.positive?(amount) ->
        {:error, gettext("Say how much to give back.")}

      Amount.compare(amount, left) == :gt ->
        {:error, gettext("Only {$left} is left to give back.", left: Amount.words(left))}

      true ->
        :ok
    end
  end

  defp told({:ok, amount}, {:ok, %Order{site_id: site_id} = order}),
    do: PluginRun.tell(Events.refund_sent(), %{order: Facts.of(order), amount: amount}, site_id)

  defp told(_stopped, _order), do: :ok

  @doc "Asks the plugins whether `amount` may go back, for the return `return_id` when it is for one."
  @spec allowed(struct(), Money.t(), String.t() | nil) :: :ok | {:error, Exception.t()}
  def allowed(%{site_id: site_id} = order, amount, return_id \\ nil) do
    asked = %{order: Facts.of(order), amount: amount}
    of_return = Map.put(asked, :return_id, return_id)

    with {:ok, _context} <- Ask.ask(Events.order_before_refund(), asked, site_id, :amount),
         {:ok, _context} <- Ask.ask(Events.refund_before_send(), of_return, site_id, :amount),
         do: :ok
  end

  defp sent(order, amount, about) do
    order
    |> payments()
    |> Enum.filter(&Money.positive?(Figures.left(&1)))
    |> Enum.reduce_while({:ok, Money.zero(amount)}, fn payment, {:ok, gone} ->
      part = Enum.min([Money.sub!(amount, gone), Figures.left(payment)], Amount)

      if Money.zero?(part),
        do: {:halt, {:ok, gone}},
        else: payment |> refunded(part, about) |> further(Money.add!(gone, part), gone)
    end)
    |> case do
      {:ok, gone} -> {:ok, gone}
      {:stopped, gone, sentence} -> {:error, stopped(gone, sentence)}
    end
  end

  defp stopped(gone, sentence),
    do: if(Money.zero?(gone), do: sentence, else: a_part(gone, sentence))

  defp further({:ok, _refund}, gone, _before), do: {:cont, {:ok, gone}}
  defp further({:error, sentence}, _gone, before), do: {:halt, {:stopped, before, sentence}}

  defp a_part(gone, sentence) do
    gettext("{$amount} went back. The rest did not: {$why} Press it again to give back the rest.",
      amount: Amount.words(gone),
      why: sentence
    )
  end

  defp refunded(payment, money, %{press: press, by: by, note: note}) do
    opts =
      Enum.reject([reference: reference(press, payment), by: by, note: note], fn {_name, value} ->
        is_nil(value)
      end)

    Pay.refund(payment, money, opts)
  end

  @doc "The reference of one part of a press: a UUID, the same for the same press and payment."
  @spec reference(String.t(), struct()) :: String.t()
  def reference(press, %{id: id}) do
    <<a::48, _version::4, b::12, _variant::2, c::62, _rest::binary>> =
      :crypto.hash(:sha256, "refund " <> press <> id)

    Ecto.UUID.load!(<<a::48, 8::4, b::12, 2::2, c::62>>)
  end

  @doc """
  Gives all the money of the order back, lets go of what is held, and cancels it, as the person of `opts`. The plugins are asked
  about the cancel first, so none refuses once the money is on its way.
  """
  @spec cancel(struct(), String.t() | nil, keyword()) ::
          {:ok, struct()} | {:error, String.t() | Exception.t()}
  def cancel(%{state: state}, _why, _opts) when state in [:done, :ended],
    do: {:error, over(state)}

  def cancel(%{id: id, site_id: site_id} = order, why, opts) do
    about = %{press: "cancel " <> id, by: opts[:actor] && opts[:actor].id, note: why}
    asked = %{order: Facts.of(order), change: :cancel}

    with {:ok, told} <- Ask.ask(Events.order_before_change(), asked, site_id, :state),
         :ok <- let_go(order),
         :ok <- all_back(order, about),
         {:ok, order} <- order(id, site_id) do
      order
      |> Ash.update(%{end_reason: why}, opts ++ [action: :cancel, context: told])
    end
  end

  defp over(:done),
    do: gettext("This order is delivered. Give its money back with Refund instead.")

  defp over(:ended), do: gettext("This order is canceled.")

  defp let_go(order) do
    order
    |> payments()
    |> Enum.filter(&(&1.status == :authorized))
    |> Enum.reduce_while(:ok, fn payment, :ok ->
      case Pay.let_go(payment) do
        :ok ->
          {:ok, _nobody_looks} = Paying.put_away(payment)
          {:cont, :ok}

        {:error, sentence} ->
          {:halt, {:error, sentence}}
      end
    end)
  end

  defp all_back(order, about) do
    left = left(order)

    if Money.zero?(left),
      do: :ok,
      else: with({:ok, _gone} <- give(order, left, about), do: :ok)
  end

  @doc "The payments of an order, the newest first: those of its own kind of money."
  @spec payments(struct()) :: [Payment.t()]
  def payments(%{id: id, site_id: site_id, test: test?, total: total}) do
    currency = to_string(total.currency)
    key_set = if test?, do: :test, else: :live

    Payment
    |> Ash.Query.filter(order_id == ^id and key_set == ^key_set and currency == ^currency)
    |> Ash.Query.sort(provider_created_at: :desc, id: :desc)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  @doc "The order `id` of the store, read as the system once the action has judged who asks."
  @spec order(String.t(), String.t()) :: {:ok, struct()} | {:error, term()}
  def order(id, site_id), do: Ash.get(Order, id, tenant: site_id, authorize?: false)
end
