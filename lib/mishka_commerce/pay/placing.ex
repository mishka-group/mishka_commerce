# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Placing do
  @moduledoc """
  Whoever writes orders gives a module with this one function, named by `c:MishkaCommerce.Area.placing/0`:

      @behaviour MishkaCommerce.Pay.Placing

      @impl true
      def place(checkout, payment) do
        Placing.all_or_nothing(Order, fn ->
          order = order_of(checkout)
          Pay.settle(checkout, payment, %{id: order.id, cart_id: ..., cart_version: ..., total: order.total})
        end)
      end

  ## What it has to do

    * In one transaction: write the order of what was bought
      (`MishkaCommerce.Carts.Snapshot.of/1` of the checkout), unless the cart or `checkout.order_id` has one
      already, and call `MishkaCommerce.Pay.settle/3` with it. On `{:error, _}` nothing of the order may stay, and
      the answer is what `settle/3` said: `all_or_nothing/2` does both. For an attempt with
      `for_order_id` the order is that one.
    * **It is called again and again**, by a job, until the money has its order: after a crash, twice at once, after
      it is done. `settle/3` says `:ok` or `:part` once and `:already` after that, and only the first is a reason to
      ship, to count or to write to the buyer.
    * It never runs inside what hears `mishka_pay:payment:changed`, which is stopped after some seconds.
    * `{:refuse, sentence}` when the order cannot be placed now, because a thing in it is sold out. The person who
      pressed Accept reads the sentence, and the money can still be given back.

  The payment is `nil` for an order that costs nothing.

  `money_moved/2` is optional. It is told each time a payment that has an order changed, whatever changed: it was taken, given
  back or asked for by a bank. It counts the money of the order again (`MishkaCommerce.Pay.figures/3`). When it does not
  answer `{:ok, _}` it is told again later.
  """

  alias MishkaCommerce.Pay.{Checkout, Payment, Settling}

  @type answer :: Settling.answer() | {:refuse, String.t()}

  @callback place(Checkout.t(), Payment.t() | nil) :: answer()
  @callback money_moved(order_id :: String.t(), site_id :: String.t()) ::
              {:ok, term()} | {:error, term()}
  @optional_callbacks money_moved: 2

  @doc """
  Runs `fun` in one transaction and gives its answer as it is. `{:error, _}` and `{:refuse, _}` take back everything
  that was written in it. An action inside that fails ends the transaction at once, and its error is the answer.
  """
  @spec all_or_nothing(module(), (-> said)) :: said | {:error, term()} when said: tuple()
  def all_or_nothing(resource, fun) do
    case Ash.transaction(resource, fn -> kept(fun.()) end) do
      {:ok, {:kept, answer}} -> answer
      {:error, error} -> {:error, error}
    end
  catch
    {__MODULE__, refused} -> refused
  end

  defp kept({said, _why} = refused) when said in [:error, :refuse],
    do: throw({__MODULE__, refused})

  defp kept(answer), do: {:kept, answer}
end
