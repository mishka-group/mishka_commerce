# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Settling do
  @moduledoc """
  Gives the buyer what a return is for. A person of the store presses once (`MishkaCommerce.settle_return/2`).

  | The buyer gets | What happens |
  |---|---|
  | money | it goes back the way it was paid, the newest payment first. What was paid with store credit is store credit again |
  | store credit | it is on their account at once, and the store keeps the money |
  | another one | a new order that costs nothing, with the same pieces for the same address |

  ## Never more than was paid, and never twice

  What the return is worth is held against what is left: of the payments (`MishkaCommerce.Pay.Figures.left/1`) and of the store credit the
  order was paid with. It is decided under the lock of the order and kept on the return (`MishkaCommerce.Returns.Plan`) before a provider
  is asked. Each part is refunded under a reference made of the return and the payment, so the same press again, and the job that goes on
  after a server stopped, ask for the same refund (`MishkaCommerce.Pay.Refunding`).

  Money the store keeps since it gave store credit for it is noted on its payment (`credited`), so no later refund gives it too.

  A provider that says no before anything moved leaves the return as it was, with its sentence. One that said nothing, or refused the
  second part, leaves it `:settling`, and the next press or the job goes on.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCommerce.{Amount, Buyers, Pay}
  alias MishkaCommerce.Buyers.{Customer, StoreCredit}
  alias MishkaCommerce.Orders.Changes.Happened
  alias MishkaCommerce.Orders.{Counting, GivingBack}
  alias MishkaCommerce.Pay.{Figures, GoingBack}
  alias MishkaCommerce.Pay.Settling, as: Payments
  alias MishkaCommerce.Returns.{Another, Noting, Plan, Return}

  @type answer :: {:ok, struct()} | {:error, String.t() | Exception.t()}

  @doc "What the return is worth to its buyer: the pieces, less the postage, with that of the first parcel when the store was at fault."
  @spec due(struct()) :: Money.t()
  def due(%{wants: :another, items: items}), do: Money.zero(items)

  def due(%{items: items, postage: postage, delivery_back: first}) do
    whole = Money.add!(items, first)
    if postage, do: Amount.left(whole, postage), else: whole
  end

  @doc "How that would be given now: `money` as it was paid, and `credit` on the account."
  @spec would(struct(), struct()) :: %{money: Money.t(), credit: Money.t()}
  def would(return, order) do
    plan = plan(return, order)
    currency = order.total.currency
    credit = if plan[:credit], do: Amount.held(plan.credit), else: Amount.of(currency, 0)

    %{
      money: plan.money |> Enum.map(&Amount.held(&1.amount)) |> Amount.total(currency),
      credit: credit
    }
  end

  @doc "Settles the return as `actor`. A return that is settled already is answered as it is."
  @spec settle(String.t(), String.t(), map() | nil) :: answer()
  def settle(id, site_id, actor) do
    with {:ok, return} <- return(id, site_id),
         {:ok, order} <- GivingBack.order(return.order_id, site_id),
         :ok <- allowed(return, order),
         {:ok, return} <- decided(return, actor),
         do: go_on(return, order, actor)
  end

  defp return(id, site_id) do
    case Ash.get(Return, id, tenant: site_id, authorize?: false, not_found_error?: false) do
      {:ok, %Return{} = return} -> {:ok, return}
      _none -> {:error, dgettext("errors", "This return is not one of the store.")}
    end
  end

  defp allowed(%{state: :received, wants: wants} = return, order) when wants != :another do
    case due(return) do
      due -> if Money.zero?(due), do: :ok, else: GivingBack.allowed(order, due, return.id)
    end
  end

  defp allowed(_another_or_on_its_way, _order), do: :ok

  defp decided(%{id: id, order_id: order_id, site_id: site_id} = return, actor) do
    transact(fn ->
      order = Counting.locked(order_id, site_id)
      now = locked(id, site_id)

      cond do
        now.state in [:settling, :settled] -> {:ok, now}
        now.state != :received -> {:error, not_yet(now.state)}
        now.wants != return.wants -> {:error, changed()}
        true -> planned(now, plan(now, order), actor)
      end
    end)
  end

  defp planned(return, plan, actor) do
    if plan[:credit] && account(return) == nil do
      {:error,
       gettext("This buyer has no account for store credit. Give the money back instead.")}
    else
      write(return, :system_plan, %{plan: plan, settled_by_id: actor && actor.id})
    end
  end

  defp changed, do: gettext("Somebody changed this return at the same moment. Look at it again.")
  defp not_yet(:asked), do: gettext("Approve it first.")
  defp not_yet(:approved), do: gettext("Say that it came back first.")
  defp not_yet(:declined), do: gettext("This return is declined.")

  ## The plan

  defp plan(%{wants: :another}, _order), do: %{money: [], kept: []}

  defp plan(%{wants: wants} = return, order) do
    due = due(return)
    spent = credit_left(order)

    case wants do
      :money ->
        {parts, rest} = of_payments(order, due)
        built(%{money: parts}, least(rest, spent), least(rest, spent))

      :credit ->
        spent_back = least(due, spent)
        {parts, _rest} = of_payments(order, Money.sub!(due, spent_back))
        kept = parts |> Enum.map(&Amount.held(&1.amount)) |> Amount.total(due.currency)
        built(%{kept: parts}, Money.add!(spent_back, kept), spent_back)
    end
  end

  defp built(parts, credit, spent_back) do
    plan = Map.merge(%{money: [], kept: []}, parts)

    if Money.zero?(credit),
      do: plan,
      else: Map.merge(plan, %{credit: Amount.kept(credit), spent_back: Amount.kept(spent_back)})
  end

  defp least(one, other), do: Enum.min([one, other], Amount)

  defp of_payments(order, due) do
    order
    |> GivingBack.payments()
    |> Enum.reduce({[], due}, fn payment, {parts, rest} ->
      part = least(rest, Figures.left(payment))

      if Money.positive?(part),
        do:
          {[%{payment_id: payment.id, amount: Amount.kept(part)} | parts], Money.sub!(rest, part)},
        else: {parts, rest}
    end)
    |> then(fn {parts, rest} -> {Enum.reverse(parts), rest} end)
  end

  defp credit_left(%{id: id, site_id: site_id, total: %{currency: currency}}) do
    StoreCredit
    |> Ash.Query.filter(order_id == ^id and kind in [:spent, :refund])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(& &1.amount)
    |> Enum.filter(&(&1.currency == currency))
    |> Amount.total(currency)
    |> then(&Amount.left(Amount.of(currency, 0), &1))
  end

  ## The money on its way

  defp go_on(%{state: :settled} = return, _order, _actor), do: {:ok, return}

  defp go_on(return, order, actor) do
    with {:error, error} <- done(return, order, actor), do: stopped(return, order, error)
  end

  defp done(%{wants: :another} = return, order, actor) do
    with {:ok, another} <- Another.make(return, order, actor),
         do: settled(return, actor, %{replacement_id: another.id}, another)
  end

  defp done(return, order, actor) do
    with :ok <- sent(return, order, actor) do
      _or_by_the_job = Counting.count(order.id, order.site_id)
      settled(return, actor, %{given: given(return)}, nil)
    end
  end

  @doc "Goes on with a return whose money a stopped server left on its way."
  @spec resume(struct()) :: answer()
  def resume(%{site_id: site_id, settled_by_id: by} = return) do
    with {:ok, order} <- GivingBack.order(return.order_id, site_id),
         do: go_on(return, order, by && %{id: by})
  end

  defp sent(%{plan: plan} = return, order, actor) do
    payments = Map.new(GivingBack.payments(order), &{&1.id, &1})

    Enum.reduce_while(Plan.of(plan).money, :ok, fn %{payment_id: id, amount: amount}, :ok ->
      opts = [reference: GivingBack.reference(press(return), payments[id])]
      opts = if actor, do: opts ++ [by: actor.id], else: opts

      case Pay.refund(payments[id], Amount.held(amount), opts) do
        {:ok, _refund} -> {:cont, :ok}
        {:error, error} -> {:halt, {:error, error}}
      end
    end)
  end

  defp press(%{id: id, settling_at: at}), do: "return #{id} #{DateTime.to_unix(at, :microsecond)}"

  defp stopped(return, order, error) do
    sentence = said(error)

    transact(fn ->
      _order = Counting.locked(order.id, order.site_id)
      now = locked(return.id, return.site_id)
      action = if moved?(now, order), do: :system_trouble, else: :system_unplan
      if now.state == :settling, do: write(now, action, %{trouble: sentence}), else: {:ok, now}
    end)

    {:error, sentence}
  end

  defp moved?(%{wants: :another}, _order), do: false

  defp moved?(return, order) do
    order
    |> GivingBack.payments()
    |> Enum.any?(&(GoingBack.find(&1, GivingBack.reference(press(return), &1)) != nil))
  end

  defp said("" <> sentence), do: String.slice(sentence, 0, 300)
  defp said(%{message: "" <> sentence}), do: said(sentence)
  defp said(%{errors: [error | _others]}), do: said(error)

  defp said(_another),
    do: gettext("It did not work. Try it again in a moment.")

  ## What is written once it is done

  defp settled(%{id: id, order_id: order_id, site_id: site_id}, actor, facts, another) do
    transact(fn ->
      order = Counting.locked(order_id, site_id)
      now = locked(id, site_id)
      if now.state == :settling, do: closed(now, order, actor, facts, another), else: {:ok, now}
    end)
  end

  defp closed(return, order, actor, facts, another) do
    plan = Plan.of(return.plan)
    :ok = Noting.of_return(return, return.settling_at)

    with {:ok, _line} <- credited(return, plan, order),
         {:ok, _event} <- history(order, return, facts, actor, another),
         do: write(return, :system_settled, Map.merge(%{given: nil}, facts))
  end

  defp credited(_return, %{credit: nil}, _order), do: {:ok, nil}

  defp credited(%{id: id, site_id: site_id} = return, %{credit: credit, kept: kept}, order) do
    amount = Amount.held(credit)

    with :ok <- Enum.reduce_while(kept, :ok, &kept(&1, &2, site_id)),
         {:ok, _line} <- Buyers.refund_as_credit(account(return), amount, id, order.id),
         do: Noting.write(order, amount, :credit, id)
  end

  defp kept(%{payment_id: id, amount: part}, :ok, site_id) do
    payment = Payments.payment(id, site_id, :for_update)
    part = Amount.held(part)

    if Amount.compare(part, Figures.left(payment)) == :gt do
      {:halt, {:error, InvalidChanges.exception(fields: [:state], message: changed())}}
    else
      credited = Decimal.add(payment.credited, part.amount)
      Payments.write(payment, :system_credited, %{credited: credited})
      {:cont, :ok}
    end
  end

  defp history(order, return, facts, actor, another) do
    facts =
      case {return.wants, facts[:given]} do
        {:another, _none} -> %{"what" => "another", "other" => another.number}
        {:credit, given} -> %{"what" => "credit", "credit" => Amount.kept(given)}
        {:money, given} -> %{"what" => "refunded", "back" => Amount.kept(given)}
      end

    Happened.write(order, :return, Map.put(Happened.done_by(actor), :facts, facts))
  end

  defp given(%{plan: plan, items: %{currency: currency}}) do
    %{money: money, credit: credit} = Plan.of(plan)
    credit = if credit, do: [Amount.held(credit)], else: []
    money |> Enum.map(&Amount.held(&1.amount)) |> Kernel.++(credit) |> Amount.total(currency)
  end

  @doc "Whether the return has a buyer whose account can take store credit."
  @spec account(struct()) :: struct() | nil
  def account(%{customer_id: nil}), do: nil

  def account(%{customer_id: id, site_id: site_id}) do
    case Ash.get!(Customer, id, tenant: site_id, authorize?: false, not_found_error?: false) do
      %{merged_into_id: "" <> _ = kept} -> account(%{customer_id: kept, site_id: site_id})
      %{erased_at: nil} = customer -> customer
      _gone -> nil
    end
  end

  defp locked(id, site_id),
    do: Ash.get!(Return, id, tenant: site_id, authorize?: false, lock: :for_update)

  @doc "One of the system's notes on a return."
  @spec write(struct(), atom(), map()) :: {:ok, struct()} | {:error, term()}
  def write(%{site_id: site_id} = return, action, input),
    do: Ash.update(return, input, action: action, tenant: site_id, authorize?: false)

  defp transact(fun) do
    case Ash.transact(Return, fn -> unwrapped(fun.()) end) do
      {:ok, {:refused, sentence}} -> {:error, sentence}
      answer -> answer
    end
  end

  defp unwrapped({:ok, return}), do: return
  defp unwrapped({:error, "" <> sentence}), do: {:refused, sentence}
  defp unwrapped({:error, error}), do: {:error, error}
end
