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

  alias MishkaCommerce.{Amount, Events, Pay}
  alias MishkaCommerce.Money, as: Old
  alias MishkaCommerce.Orders.{Counting, Facts, Order, Paying}
  alias MishkaCommerce.Pay.{Figures, Payment}
  alias MishkaCommerce.Resources.Changes.Ask

  @doc "What of the money of `order` can still go back, all its payments together."
  @spec left(struct()) :: Old.t()
  def left(order), do: order |> payments() |> Enum.map(&Figures.left/1) |> together(order)

  @doc "What of it is only held on a card, and is let go when the order is canceled."
  @spec held(struct()) :: Old.t()
  def held(order) do
    held = for %{status: :authorized} = payment <- payments(order), do: Pay.amount(payment)
    together(held, order)
  end

  defp together(amounts, %{currency: currency}),
    do: amounts |> Amount.total(currency) |> Old.from_pay()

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
  Gives `minor` of the order back, or all that is left when it is nil. `press` names the press, `by` who does it, `note` why.
  """
  @spec give(struct(), pos_integer() | nil, %{
          press: String.t(),
          by: String.t() | nil,
          note: String.t() | nil
        }) :: {:ok, Old.t()} | {:error, String.t() | Exception.t()}
  def give(order, minor, about) do
    left = left(order)
    minor = minor || left.minor

    with :ok <- fits(minor, left, order),
         :ok <- may(order, minor) do
      sent(order, minor, about)
    end
  end

  defp fits(_minor, %{minor: 0}, _order), do: {:error, gettext("Nothing is left to give back.")}

  defp fits(minor, %{minor: left} = money, _order) when minor > left,
    do: {:error, gettext("Only {$left} is left to give back.", left: Old.format(money))}

  defp fits(minor, _left, _order) when minor < 1,
    do: {:error, gettext("Say how much to give back.")}

  defp fits(_minor, _left, _order), do: :ok

  defp may(%{site_id: site_id} = order, minor) do
    asked = %{order: Facts.of(order), amount_minor: minor}

    case Ask.ask(Events.order_before_refund(), asked, site_id, :amount_minor) do
      {:ok, _context} -> :ok
      {:error, refusal} -> {:error, refusal}
    end
  end

  defp sent(order, minor, about) do
    order
    |> payments()
    |> Enum.filter(&Money.positive?(Figures.left(&1)))
    |> Enum.reduce_while({:ok, 0}, fn payment, {:ok, gone} ->
      part = min(minor - gone, Old.from_pay(Figures.left(payment)).minor)

      if part == 0,
        do: {:halt, {:ok, gone}},
        else: payment |> refunded(money(part, order), about) |> further(gone + part, gone)
    end)
    |> case do
      {:ok, gone} -> {:ok, money(gone, order)}
      {:stopped, 0, sentence} -> {:error, sentence}
      {:stopped, gone, sentence} -> {:error, a_part(money(gone, order), sentence)}
    end
  end

  defp further({:ok, _refund}, gone, _before), do: {:cont, {:ok, gone}}
  defp further({:error, sentence}, _gone, before), do: {:halt, {:stopped, before, sentence}}

  defp a_part(gone, sentence) do
    gettext("{$amount} went back. The rest did not: {$why} Press it again to give back the rest.",
      amount: Old.format(gone),
      why: sentence
    )
  end

  defp refunded(payment, money, %{press: press, by: by, note: note}) do
    opts =
      Enum.reject([reference: reference(press, payment), by: by, note: note], fn {_name, value} ->
        is_nil(value)
      end)

    Pay.refund(payment, Old.now(money), opts)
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
         :ok <- all_back(order, about) do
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
    case left(order) do
      %{minor: 0} -> :ok
      %{minor: minor} -> with {:ok, _gone} <- give(order, minor, about), do: :ok
    end
  end

  @doc "The payments of an order, the newest first: those of its own kind of money."
  @spec payments(struct()) :: [Payment.t()]
  def payments(%{id: id, site_id: site_id, test: test?, currency: currency}) do
    key_set = if test?, do: :test, else: :live

    Payment
    |> Ash.Query.filter(order_id == ^id and key_set == ^key_set and currency == ^currency)
    |> Ash.Query.sort(provider_created_at: :desc, id: :desc)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  defp money(minor, order), do: %{Old.from_pay(Counting.total(order)) | minor: minor}

  @doc "The order `id` of the store, read as the system once the action has judged who asks."
  @spec order(String.t(), String.t()) :: {:ok, struct()} | {:error, term()}
  def order(id, site_id), do: Ash.get(Order, id, tenant: site_id, authorize?: false)
end
