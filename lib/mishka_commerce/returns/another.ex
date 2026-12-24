# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Another do
  @moduledoc """
  Sends the pieces of a return once more, by an order that costs nothing (`MishkaCommerce.Delivery.Resend.again/3`). A return that is
  settled twice, since the first of these was canceled, gets a new one.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Delivery.Resend
  alias MishkaCommerce.Orders.Changes.Happened
  alias MishkaCommerce.Orders.Counting
  alias MishkaCommerce.Orders.GivingBack
  alias MishkaCommerce.Returns.{Return, Settling}

  @leaves [:placed, :paid, :packed]

  @doc "The order that sends another one, the same one when it is asked for again."
  @spec make(struct(), struct(), map() | nil) :: {:ok, struct()} | {:error, term()}
  def make(%{id: id, replacement_id: before, site_id: site_id} = return, order, actor) do
    %{lines: lines} = Ash.load!(return, :lines, tenant: site_id, authorize?: false)

    Resend.again(order, Map.new(lines, &{&1.order_line_id, &1.quantity}),
      press: "return:#{id}:#{before}",
      by: actor
    )
  end

  @doc "Cancels that order while it did not leave, so the return can be settled again."
  @spec take_back(String.t(), String.t(), keyword()) :: {:ok, struct()} | {:error, term()}
  def take_back(id, site_id, opts) do
    scope = [tenant: site_id, authorize?: false]

    with {:ok, %{state: :settled, wants: :another} = return} <- Ash.get(Return, id, scope),
         {:ok, order} <- GivingBack.order(return.replacement_id, site_id),
         :ok <- canceled(order, opts) do
      Ash.transact(Return, fn -> undone(return, opts[:actor]) end)
    else
      {:ok, _another} -> {:error, gettext("Only another one that was sent can be taken back.")}
      {:error, error} -> {:error, error}
    end
  end

  defp undone(%{id: id, order_id: order_id, site_id: site_id}, actor) do
    order = Counting.locked(order_id, site_id)
    scope = [tenant: site_id, authorize?: false, lock: :for_update]
    told = Map.put(Happened.done_by(actor), :facts, %{"what" => "another_back"})

    with %{state: :settled} = return <- Ash.get!(Return, id, scope),
         {:ok, _event} <- Happened.write(order, :return, told),
         {:ok, waits} <- Settling.write(return, :system_unplan, %{}),
         do: waits
  end

  defp canceled(%{state: :ended}, _opts), do: :ok

  defp canceled(%{stage: stage, site_id: site_id} = order, opts) when stage in @leaves do
    why = gettext("Another one is not sent after all.")
    scope = [tenant: site_id, actor: opts[:actor], authorize?: false]

    with {:ok, _ended} <- Ash.update(order, %{end_reason: why}, [action: :cancel] ++ scope),
         do: :ok
  end

  defp canceled(_order, _opts), do: {:error, gettext("It left the store already.")}
end
