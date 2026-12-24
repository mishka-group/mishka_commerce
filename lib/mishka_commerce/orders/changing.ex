# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changing do
  @moduledoc """
  An order that is changed after it was placed and before it is packed: other quantities, a line less or more, another delivery,
  another address in the same country.

      {:ok, asked} = Changing.builder(%{lines: [%{line_id: id, quantity: 1}], added: [%{variant_id: id, quantity: 1}]})
      {:ok, bill} = Changing.bill(order, asked)
      {:ok, %Changed{order: order}} = Changing.change(order, asked, tenant: site_id, actor: seller)

  ## What stays

  A line keeps its price and its name of the day it was sold, and its discount for each unit of it. A line that is added has the price
  of now and no discount. The country stays: it decided the tax and the rates. Store credit that was spent stays spent.

  ## What it costs

  The delivery is asked again for what is sent now, and the tax by the store's service. A store with none keeps the rate each line was
  taxed with, and so does a person who chooses that while the service does not answer. An order made with no tax stays so. `bill/2` says all of it before anything is written.

  The reference of a tax names one calculation of the service. A change that keeps the rate has a tax no service counted, so its
  order loses the reference (`ref`), and the service is not told of it once it is paid. A change that leaves every line and the tax
  as they were keeps it.

  ## The money

  | The order | Then |
  |---|---|
  | costs more | it waits for the rest. `MishkaCommerce.Orders.Paying.link/3` asks for it |
  | costs less | the difference goes back (`MishkaCommerce.Orders.GivingBack`), after the change is written |
  | waits for money by hand | it waits for the new sum |

  The change is written first. When giving back fails, the order says that too much was paid, and offers it again.
  Two people at once: the second one's change is refused, since the order is not what they saw (`seen`).
  """

  use GuardedStruct
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.Customer
  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.Delivery.Follow
  alias MishkaCommerce.Delivery.Helpers.Parcels
  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Orders.{Bill, Counting, GivingBack, Order, Paying}
  alias MishkaCommerce.Orders.Helpers.Path
  alias MishkaCommerce.Pay

  guardedstruct authorized_fields: true do
    sub_field :lines, list(struct()), structs: true, authorized_fields: true, default: [] do
      field :line_id, String.t(), enforce: true, derives: "validate(uuid)"

      field :quantity, integer(),
        enforce: true,
        derives: "validate(integer, min_len=0, max_len=9999)"
    end

    sub_field :added, list(struct()), structs: true, authorized_fields: true, default: [] do
      field :variant_id, String.t(), enforce: true, derives: "validate(uuid)"

      field :quantity, integer(),
        enforce: true,
        derives: "validate(integer, min_len=1, max_len=999)"
    end

    field :delivery, String.t(), doc: "The key of another way to send it."
    field :place, struct(), struct: Snapshot.Place, doc: "Another address in the same country."

    field :taxed_as_before, boolean(),
      default: false,
      doc: "True when the person chose the rate the order has, so no service is asked."

    field :seen, integer(), doc: "The `version` of the order when it was read."
  end

  defmodule Changed do
    @moduledoc "The order after a change, what went back of its money, and what stood in the way of it."
    use GuardedStruct

    guardedstruct do
      field :order, struct(), enforce: true
      field :gave_back, struct()
      field :trouble, String.t()
    end
  end

  @typedoc "Why it is not changed, in words. `:untaxed` when it is the tax service that does not answer."
  @type refusal :: {:refuse, String.t()} | {:untaxed, String.t()}

  @doc "Whether the order can still be changed, or the sentence that says why not."
  @spec may(struct()) :: :ok | {:refuse, String.t()}
  def may(%{test: true}), do: {:refuse, gettext("A test order is not changed. Make another one.")}
  def may(%{state: :ended}), do: {:refuse, gettext("This order is canceled.")}
  def may(%{state: :done}), do: {:refuse, gettext("This order is delivered.")}

  def may(%{disputed: true}),
    do: {:refuse, gettext("The buyer's bank asks for this money back. The order stays as it is.")}

  def may(%{stage: stage}) when stage not in [:placed, :paid],
    do:
      {:refuse,
       gettext("This order is packed already. Take the step back first, or give money back.")}

  def may(%{payment_state: state}) when state in [:partly_refunded, :refunded],
    do:
      {:refuse, gettext("Money of this order went back already, so it is not changed any more.")}

  def may(%{total: total} = order) do
    cond do
      Money.zero?(total) -> {:refuse, gettext("This order costs nothing, so it is not changed.")}
      order.stage != :placed and parcels(order) != [] -> {:refuse, a_part_packed()}
      true -> :ok
    end
  end

  defp a_part_packed,
    do:
      gettext(
        "A part of this order is packed already. Open its parcel first, or give money back."
      )

  defp parcels(%{id: id, site_id: site_id}), do: id |> Follow.parcels(site_id) |> Parcels.there()

  @doc """
  Whether the address of the order can still be corrected. That goes on until it leaves: a packed one too, while the delivery costs the
  same there.
  """
  @spec may_move(struct()) :: :ok | {:refuse, String.t()}
  def may_move(%{stage: stage} = order) when stage in [:paid, :packed] do
    parcels = parcels(order)

    cond do
      Enum.any?(parcels, &(&1.state != :packed)) ->
        {:refuse, gettext("A part of this order left already, so the address stays as it is.")}

      Enum.any?(parcels, & &1.label_ref) ->
        {:refuse,
         gettext(
           "The label is bought for this address already. Open the parcel and pack it again."
         )}

      parcels == [] ->
        may(order)

      true ->
        may(%{order | stage: :placed})
    end
  end

  def may_move(order), do: may(order)

  @doc "What the order will be and cost once it is changed. Nothing is written."
  @spec bill(struct(), t()) :: {:ok, map()} | refusal()
  def bill(%{site_id: site_id} = order, %__MODULE__{} = asked) do
    order = Ash.load!(order, :lines, tenant: site_id, authorize?: false)
    place = place(order, asked)

    with :ok <- allowed(order, asked),
         {:ok, added} <- added(asked, order),
         {:ok, lines} <- kept(order, asked, added),
         {:ok, sent} <- sent(order, asked, lines, place),
         {:ok, taxed} <- taxed(order, asked, lines, sent, place) do
      order |> summed(taxed, sent, place) |> same_once_packed(order)
    end
  end

  defp allowed(order, %{lines: [], added: [], delivery: nil}), do: may_move(order)
  defp allowed(order, _asked), do: may(order)

  defp same_once_packed({:ok, %{more: more}} = answer, %{stage: :packed}) do
    if Money.zero?(more),
      do: answer,
      else:
        {:refuse,
         gettext(
           "The delivery costs another amount there, and this order is packed already. Take the step back first, then change the address."
         )}
  end

  defp same_once_packed(answer, _order), do: answer

  defp place(%{ship_to: was}, %{place: nil}), do: Shapes.to_atoms(was || %{})

  defp place(%{ship_to: was}, %{place: place}) do
    was = was || %{}
    now = place |> Map.from_struct() |> Map.reject(fn {_name, value} -> is_nil(value) end)
    Map.put(now, :country, Shapes.at(was, :country) || place.country)
  end

  defp added(%{added: []}, _order), do: {:ok, []}
  defp added(%{added: added}, %{site_id: site_id}), do: Bill.lines(added, site_id)

  defp kept(%{lines: lines}, %{lines: asked}, added) do
    wanted = Map.new(asked, &{&1.line_id, &1.quantity})

    kept =
      for line <- lines, quantity = Map.get(wanted, line.id, line.quantity), quantity > 0 do
        again(line, quantity)
      end

    case kept ++
           Enum.reject(added, &(&1.variant_id in Enum.map(kept, fn line -> line.variant_id end))) do
      [] ->
        {:refuse,
         gettext(
           "An order needs at least one item. To give all of it back, cancel and refund the order."
         )}

      all ->
        {:ok, all}
    end
  end

  defp again(line, quantity) do
    off = line.discount |> Money.mult!(quantity) |> Money.div!(line.quantity) |> Amount.round()

    line
    |> Map.from_struct()
    |> Map.merge(%{
      quantity: quantity,
      discount: off,
      total: line.unit |> Money.mult!(quantity) |> Money.sub!(off),
      was: %{tax: line.tax, total: line.total}
    })
  end

  defp sent(order, asked, lines, place) do
    same_way? = asked.delivery in [nil, Shapes.at(order.delivery, :key)]
    stays? = same_way? and asked.place == nil

    cond do
      stays? and as_before?(order, lines) -> {:ok, as_bought(order)}
      not Enum.any?(lines, & &1.delivered) -> {:ok, Bill.not_sent(lines)}
      stays? -> still_sent(order, lines, place)
      same_way? -> same_way(order, lines, place)
      true -> Bill.delivery(lines, place, asked.delivery, order.site_id)
    end
  end

  defp still_sent(order, lines, place) do
    case same_way(order, lines, place) do
      {:ok, sent} -> {:ok, sent}
      _not_offered_any_more -> {:ok, as_bought(order)}
    end
  end

  defp same_way(%{delivery: delivery, site_id: site_id} = order, lines, place) do
    with {:ok, now} <- Bill.delivery(lines, place, Shapes.at(delivery, :key), site_id),
         do: {:ok, %{now | delivery_price: Amount.left(now.delivery_price, off(order))}}
  end

  defp as_bought(order), do: Map.take(order, [:delivery, :delivery_price])

  defp off(%{delivery: delivery, delivery_price: pays}),
    do: Amount.left(delivery |> Shapes.at(:price) |> Amount.held() || pays, pays)

  defp as_before?(%{lines: before}, lines) do
    Enum.map(before, &{&1.id, &1.quantity}) == Enum.map(lines, &{Map.get(&1, :id), &1.quantity})
  end

  defp taxed(order, asked, lines, sent, place) do
    if asked.taxed_as_before or Shapes.at(order.tax, :left_out) == true,
      do: {:ok, by_rate(order, lines, sent)},
      else: taxed(order, lines, sent, place)
  end

  defp taxed(%{site_id: site_id} = order, lines, sent, place) do
    about = %{
      site_id: site_id,
      id: order.id,
      currency: to_string(order.total.currency),
      place: place,
      no_tax: no_tax?(order),
      delivery_price: sent.delivery_price,
      instead: :kept
    }

    case Bill.tax(lines, about) do
      :off -> {:ok, by_rate(order, lines, sent)}
      answer -> answer
    end
  end

  defp no_tax?(%{customer_id: nil}), do: false

  defp no_tax?(%{customer_id: id, site_id: site_id}) do
    match?(
      %{no_tax: true},
      Ash.get!(Customer, id, tenant: site_id, authorize?: false, not_found_error?: false)
    )
  end

  defp by_rate(order, lines, %{delivery_price: delivery}) do
    lines = Enum.map(lines, &%{&1 | tax: share(&1.total, rate(&1, order))})
    of_lines = order.lines |> Enum.map(& &1.tax) |> Money.sum!()
    left = Amount.left(order.tax_total, of_lines)
    of_delivery = share(delivery, {left, order.delivery_price})
    tax = Enum.reduce(lines, of_delivery, &Money.add!(&1.tax, &2))

    %{
      lines: lines,
      tax_total: tax,
      tax_included: order.tax_included,
      tax: named(order, lines, tax)
    }
  end

  defp named(%{tax: %{} = said} = order, lines, tax) do
    if Amount.same?(tax, order.tax_total) and taxed_lines(lines) == taxed_lines(order.lines),
      do: said,
      else: said |> Shapes.to_data() |> Map.delete("ref")
  end

  defp named(_nobody_counted, _lines, _tax), do: nil

  defp taxed_lines(lines),
    do:
      lines
      |> Enum.map(&{&1.reference, Amount.kept(&1.total), Amount.kept(&1.tax)})
      |> Enum.sort()

  defp rate(%{was: %{tax: tax, total: total}}, _order), do: {tax, total}

  defp rate(_added, %{lines: lines}) do
    tax = lines |> Enum.map(& &1.tax) |> Money.sum!()
    total = lines |> Enum.map(& &1.total) |> Money.sum!()
    {tax, total}
  end

  defp share(amount, {tax, total}) do
    if Money.positive?(total),
      do: amount |> Money.mult!(tax.amount) |> Money.div!(total.amount) |> Amount.round(),
      else: Money.zero(amount)
  end

  defp summed(order, taxed, sent, place) do
    sums = Bill.summed(taxed, sent)
    total = Money.sub!(sums.total, order.credit)

    cond do
      Money.negative?(total) ->
        {:refuse,
         gettext(
           "The buyer paid more than that with store credit. Cancel this order and make a new one."
         )}

      order.payment_state == :held and Amount.compare(total, order.total) == :gt ->
        {:refuse,
         gettext(
           "The money of this order is only held on the card, so it cannot cost more. Make another order for the rest."
         )}

      true ->
        {:ok,
         Map.merge(sums, %{
           lines: taxed.lines,
           delivery: Shapes.to_data(sent.delivery),
           tax_included: taxed.tax_included,
           tax: Shapes.to_data(taxed.tax),
           ship_to: Shapes.to_data(place),
           total: total,
           more: Money.sub!(total, order.total)
         })}
    end
  end

  @doc "Changes the order as the person of `opts`, and gives back what it costs less."
  @spec change(struct(), t(), keyword()) ::
          {:ok, struct()} | refusal() | {:error, term()}
  def change(%{site_id: site_id} = order, %__MODULE__{} = asked, opts) do
    with {:ok, bill} <- bill(order, asked),
         given = bill |> Map.delete(:more) |> Map.put(:seen, asked.seen),
         {:ok, order} <- amended(order, given, opts) do
      settled(order, waited(order), site_id, opts)
    end
  end

  defp amended(%{site_id: site_id} = order, %{lines: lines} = given, opts) do
    case Ash.update(order, given, [action: :change] ++ opts) do
      {:ok, order} -> {:ok, order}
      refused -> Bill.short(lines, refused, site_id, holds(order))
    end
  end

  defp holds(%{site_id: site_id} = order) do
    %{lines: lines} = Ash.load!(order, :lines, tenant: site_id, authorize?: false)
    for %{variant_id: "" <> id, quantity: quantity} <- lines, into: %{}, do: {id, quantity}
  end

  defp waited(order) do
    case Paying.waiting(order) do
      nil -> nil
      payment -> if not Amount.same?(Pay.amount(payment), Path.missing(order)), do: payment
    end
  end

  defp settled(order, nil, site_id, opts) do
    :ok = Pay.order_changed(site_id, %{id: order.id, total: order.total})
    {:ok, order} = Counting.count(order.id, site_id)
    back(order, opts)
  end

  defp settled(order, waited, _site_id, opts) do
    way = Counting.paid_with(order)

    with {:ok, _ended} <- Paying.no_longer(waited, opts[:actor]),
         {:ok, order} <- Paying.by_hand(order, way) do
      back(order, opts)
    else
      {:error, sentence} ->
        Changed.builder(%{order: order, trouble: worded(sentence, still_old())})
    end
  end

  defp back(%{id: id} = order, opts) do
    more = too_much(order)
    press = "change #{id} #{Amount.plain(order.total)}"

    if Money.zero?(more) do
      Changed.builder(%{order: order})
    else
      case MishkaCommerce.give_order_money_back(id, press, %{amount: more},
             tenant: order.site_id,
             actor: opts[:actor]
           ) do
        {:ok, now} -> Changed.builder(%{order: now, gave_back: more})
        {:error, error} -> Changed.builder(%{order: order, trouble: worded(error, stayed())})
      end
    end
  end

  @doc "What the store has of the order's money beyond what it costs, and has not sent back yet."
  @spec too_much(struct()) :: Money.t()
  def too_much(%{id: id, site_id: site_id} = order) do
    total = order.total
    figures = Pay.figures(site_id, id, total)
    back = Money.add!(figures.refunded, figures.going_back)
    owed = if order.state == :ended, do: back, else: Money.add!(back, total)
    Enum.min([Amount.left(figures.paid, owed), GivingBack.left(order)], Amount)
  end

  defp worded("" <> sentence, _otherwise), do: sentence
  defp worded(_error, otherwise), do: otherwise

  defp stayed, do: gettext("The money did not go back. Give it back on the page of the order.")

  defp still_old do
    gettext(
      "The order is changed, but it still waits for the sum it had before. Tell the buyer the new sum, and change the order once more."
    )
  end

  @doc "The order `id` as it is now."
  @spec now(String.t(), String.t()) :: struct()
  def now(id, site_id), do: Ash.get!(Order, id, tenant: site_id, authorize?: false)
end
