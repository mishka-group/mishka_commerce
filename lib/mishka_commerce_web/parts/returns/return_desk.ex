# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Returns.ReturnDesk do
  @moduledoc """
  One return as the person at the desk sees it: what to do next, what they may do to it, and what the buyer would get now. `of/2` reads it
  and the page draws it. A button the person may not press is not in it; the resource refuses it too.
  """

  use GuardedStruct
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Delivery.Follow
  alias MishkaCommerce.Orders.GivingBack
  alias MishkaCommerce.Pay.{Figures, Keys}
  alias MishkaCommerce.Returns.{Return, Rules, Settling, Ways}
  alias MishkaCommerceWeb.Parts.Returns.{ReturnMoves, ReturnWords}

  guardedstruct do
    sub_field :next, struct() do
      field :event, String.t(), enforce: true
      field :label, String.t(), enforce: true
      field :icon, String.t(), enforce: true
    end

    field :can, list(atom()), default: [], doc: "What the person may do to it now, by name."
    field :due, struct(), enforce: true, doc: "What the buyer gets for it."
    field :money, struct(), doc: "What of that goes back the way it was paid."
    field :credit, struct(), doc: "What of that goes on their account."
    field :by_hand, boolean(), default: false, doc: "Whether a person hands the money over."

    field :of_buyer, integer(),
      default: 0,
      doc: "How many returns this buyer asked for, this one with them."

    field :wishes, list(tuple()), default: []
    field :ways, list(tuple()), default: []
  end

  @doc "The return of the page as `user` sees it, loaded as the page does."
  @spec of(struct(), map()) :: t()
  def of(%{order_id: order_id, site_id: site_id} = return, user) do
    order = Follow.order(order_id, site_id)
    can = can(return, user)
    would = if return.state == :received, do: Settling.would(return, order), else: %{}

    {:ok, desk} =
      %{
        next: next(return, can),
        can: can,
        due: return.given || Settling.due(return),
        money: would[:money],
        credit: would[:credit],
        by_hand: return.wants == :money and by_hand?(order),
        of_buyer: of_buyer(return),
        wishes: for(one <- wishes(return), do: {ReturnWords.wants(one), to_string(one)}),
        ways: ways(return)
      }
      |> Map.reject(fn {_name, value} -> is_nil(value) end)
      |> builder()

    desk
  end

  defp next(%{state: :asked}, _can),
    do: %{event: "approve", label: gettext("Approve"), icon: "check"}

  defp next(%{state: :approved, faulty: true}, _can),
    do: %{event: "write_off", label: gettext("It came back"), icon: "box"}

  defp next(%{state: :approved, site_id: site_id}, _can) do
    if Rules.on?(:restock, site_id),
      do: %{event: "restock", label: gettext("It came back, sell it again"), icon: "box"},
      else: %{event: "write_off", label: gettext("It came back"), icon: "box"}
  end

  defp next(%{state: state} = return, can) when state in [:received, :settling] do
    if :settle in can,
      do: %{event: "ask_settle", label: settle(return), icon: icon(return.wants)}
  end

  defp next(_closed, _can), do: nil

  defp settle(%{state: :settling}), do: gettext("Try again")
  defp settle(%{wants: :money}), do: gettext("Give the money back")
  defp settle(%{wants: :credit}), do: gettext("Give store credit")
  defp settle(%{wants: :another}), do: gettext("Send another one")

  defp icon(:another), do: "truck"
  defp icon(_money), do: "back"

  defp can(%{state: state} = return, user) do
    refund? = ReturnMoves.may?(user, :refund)

    for {what, true} <- [
          decline: state == :asked,
          other_shelf: state == :approved and not return.faulty,
          wants: state in [:asked, :approved, :received],
          way: state in [:asked, :approved],
          label: state in [:asked, :approved] and labelled?(return.way_back),
          settle: refund? and (state == :received or stuck?(return)),
          take_back_another: refund? and state == :settled and not_sent?(return.replacement),
          order: ReturnMoves.may?(user, :order),
          customer: return.customer_id != nil and ReturnMoves.may?(user, :customer)
        ],
        do: what
  end

  defp stuck?(%{state: :settling, trouble: trouble}), do: trouble != nil
  defp stuck?(_another), do: false

  defp not_sent?(%{stage: stage, state: state}), do: stage in [:placed, :paid] and state != :ended
  defp not_sent?(nil), do: false

  defp labelled?(key), do: match?(%{labelled: true}, Ways.find(key))

  defp by_hand?(order) do
    order
    |> GivingBack.payments()
    |> Enum.any?(&(Keys.by_hand?(&1.provider) and Money.positive?(Figures.left(&1))))
  end

  defp wishes(%{site_id: site_id, wants: wants}), do: Enum.uniq(Rules.wants(site_id) ++ [wants])

  defp ways(%{site_id: site_id, way_back: way}) do
    offered = for one <- Ways.offered(site_id), do: {ReturnWords.translated(one.label), one.key}

    if List.keymember?(offered, way, 1),
      do: offered,
      else: offered ++ [{ReturnWords.way(way), way}]
  end

  defp of_buyer(%{customer_id: nil}), do: 1

  defp of_buyer(%{customer_id: customer_id, site_id: site_id}) do
    Return
    |> Ash.Query.filter(customer_id == ^customer_id and not test)
    |> Ash.count!(tenant: site_id, authorize?: false)
  end
end
