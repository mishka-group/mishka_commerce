# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Apply do
  @moduledoc """
  What the discounts of a cart come to. `apply/2` is pure: it takes the cart and what is on offer, reads
  nothing and writes nothing.

      Apply.apply(cart, offered)
      #=> %Applied{items: Money.new(:USD, "48.00"), off: Money.new(:USD, "4.80"), parts: [%Applied.Parts{...}], ...}

  ## Which ones count

  One code for an order. Of two automatic discounts on the items the one that saves the buyer more. Two
  discounts count together when each of them allows the other (`together`): `:any` allows every other,
  `:delivery` allows free delivery, `:none` nothing. Of everything that is allowed the buyer gets what saves
  the most; of two that save the same, the one with fewer discounts, so a code is not used for nothing.

  With the store's switch off (`with_free_delivery`), a cart that gets free delivery takes no code.

  Free delivery whose price is not known yet still wins over nothing.

  ## How much

  The automatic discount first, then the code on what is left of each line, then the delivery. A percent is rounded
  once, on the whole, half up, and then shared over the lines (`MishkaCommerce.Amount.share/2`), so the parts always add
  up to the whole. Nothing goes below zero.

  | Kind | Takes off |
  |---|---|
  | `percent` | that part of the lines it is for |
  | `amount` | the amount, at most the lines it is for |
  | `buy_x_get_y` | for every `buy + get` units it is for, `percent` off `get` units, the cheapest |
  | `free_delivery` | the delivery |
  | a plugin's | what `c:MishkaCommerce.Plugin.DiscountKind.take_off/3` says, each line held to what is left of it |
  """

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Offers.{Applied, Cart, Kinds, Offer, Offered, WhyNot}

  @free_delivery "free_delivery"

  @doc "The cart with its discounts."
  @spec apply(Cart.t(), Offered.t()) :: Applied.t()
  def apply(%Cart{} = cart, %Offered{} = offered) do
    items = Cart.items(cart)
    automatic = Enum.filter(offered.automatic, &is_nil(why_not(&1, cart, items)))
    {code, why_not} = code(offered, automatic, cart, items)

    best =
      automatic
      |> sets(code)
      |> Enum.map(&counted(&1, cart, items))
      |> Enum.max_by(&worth/1, &worth_more?/2)

    %{best | why_not: why_not || left_out(code, best)}
  end

  @doc "Why this offer cannot count for the cart whatever else is in it, or nil when it can."
  @spec why_not(Offer.t(), Cart.t()) :: WhyNot.t() | nil
  def why_not(%Offer{} = offer, %Cart{} = cart), do: why_not(offer, cart, Cart.items(cart))

  defp why_not(%Offer{state: state} = offer, _cart, _items) when state != :on,
    do: WhyNot.new(state, offer)

  defp why_not(%Offer{closed: closed} = offer, _cart, _items) when not is_nil(closed),
    do: WhyNot.new(closed, offer)

  defp why_not(%Offer{refusal: refusal} = offer, _cart, _items) when is_binary(refusal),
    do: WhyNot.new(:refused, offer)

  defp why_not(%Offer{cart_from: from} = offer, cart, items) do
    if from && Amount.compare(items, from) == :lt,
      do: WhyNot.new(:cart_from, offer, Money.sub!(from, items)),
      else: nothing_fits(offer, cart)
  end

  defp nothing_fits(offer, cart) do
    case fitting(offer, cart.lines) do
      [] -> WhyNot.new(:nothing_fits, offer)
      _some -> nil
    end
  end

  ## The code

  defp code(%Offered{code: nil}, _automatic, _cart, _items), do: {nil, nil}

  defp code(%Offered{code: reason}, _automatic, _cart, _items) when is_atom(reason),
    do: {nil, WhyNot.new(reason)}

  defp code(%Offered{code: offer, with_free_delivery: with?}, automatic, cart, items) do
    free? = cart.delivery_free or Enum.any?(automatic, &(&1.kind == @free_delivery))

    case why_not(offer, cart, items) do
      nil when free? and not with? -> {nil, WhyNot.new(:free_delivery, offer)}
      nil -> {offer, nil}
      why_not -> {nil, why_not}
    end
  end

  defp left_out(nil, _best), do: nil

  defp left_out(%Offer{id: id} = offer, %Applied{parts: parts}) do
    cond do
      Enum.any?(parts, &(&1.discount_id == id)) -> nil
      parts == [] -> WhyNot.new(:saves_nothing, offer)
      Enum.all?(parts, &(&1.kind == @free_delivery)) -> WhyNot.new(:delivery_saves_more, offer)
      true -> WhyNot.new(:saves_less, offer)
    end
  end

  ## Which go together

  defp sets(automatic, code) do
    {delivery, items} = Enum.split_with(automatic, &(&1.kind == @free_delivery))

    for one <- [nil | items], two <- Enum.uniq([nil, code]), three <- [nil | delivery] do
      Enum.reject([one, two, three], &is_nil/1)
    end
    |> Enum.filter(&together?/1)
  end

  defp together?([]), do: true

  defp together?([offer | others]),
    do: Enum.all?(others, &(allows?(offer, &1) and allows?(&1, offer))) and together?(others)

  defp allows?(%{together: :any}, _other), do: true
  defp allows?(%{together: :delivery}, %{kind: @free_delivery}), do: true
  defp allows?(_offer, _other), do: false

  defp worth(%Applied{parts: parts} = applied) do
    unknown? = is_nil(applied.delivery) and Enum.any?(parts, &(&1.kind == @free_delivery))
    typed = Enum.count(parts, &(not &1.automatic))

    {Money.add!(applied.off, applied.delivery_off), {unknown?, -length(parts), -typed}}
  end

  defp worth_more?({saved, others}, {less, their_others}) do
    case Amount.compare(saved, less) do
      :eq -> others >= their_others
      order -> order == :gt
    end
  end

  ## How much

  defp counted(offers, cart, items) do
    lines = Map.new(cart.lines, &{&1.id, Money.mult!(&1.unit, &1.quantity)})

    {parts, {left, delivery}} =
      Enum.map_reduce(offers, {lines, cart.delivery}, fn offer, {left, delivery} ->
        part = part(offer, cart, left, delivery)
        off = Map.merge(left, part.lines, fn _id, had, off -> Money.sub!(had, off) end)
        {part, {off, delivery && Money.sub!(delivery, part.delivery)}}
      end)

    off = parts |> Enum.map(& &1.amount) |> total(cart)
    delivery_off = parts |> Enum.map(& &1.delivery) |> total(cart)
    saved = Map.new(lines, fn {id, was} -> {id, Money.sub!(was, Map.fetch!(left, id))} end)

    {:ok, applied} =
      Applied.builder(%{
        currency: cart.currency,
        items: items,
        off: off,
        delivery: delivery,
        delivery_off: delivery_off,
        total: total([Money.sub!(items, off) | List.wrap(delivery)], cart),
        parts: parts,
        lines: saved
      })

    applied
  end

  defp part(%Offer{} = offer, cart, left, delivery) do
    lines = taken(offer, cart, left)

    %{
      discount_id: offer.id,
      code_id: offer.code_id,
      name: offer.name,
      kind: offer.kind,
      automatic: offer.automatic,
      fixed: offer.fixed,
      amount: lines |> Map.values() |> total(cart),
      delivery: total(if(offer.kind == @free_delivery, do: List.wrap(delivery), else: []), cart),
      lines: lines
    }
  end

  defp taken(%Offer{kind: @free_delivery}, _cart, _left), do: %{}

  defp taken(offer, cart, left) do
    fitting = fitting(offer, cart.lines)

    left =
      left
      |> Map.take(Enum.map(fitting, & &1.id))
      |> Map.reject(fn {_id, had} -> Money.zero?(had) end)

    whole = left |> Map.values() |> total(cart)

    case offer.fixed do
      nil -> offer |> off(fitting, left, whole, cart) |> held(left)
      fixed -> [fixed, whole] |> Enum.min(Amount) |> parted(left)
    end
  end

  defp off(%Offer{plugin: plugin} = offer, fitting, left, _whole, cart) when not is_nil(plugin) do
    lines = Enum.map(fitting, &{&1, Map.get(left, &1.id) || total([], cart)})
    Kinds.take_off(offer, lines, cart.currency)
  end

  defp off(%Offer{kind: "percent", percent: percent}, _fitting, left, whole, _cart),
    do: whole |> Amount.percent(percent) |> parted(left)

  defp off(%Offer{kind: "amount", amount: amount}, _fitting, left, whole, _cart),
    do: [amount, whole] |> Enum.min(Amount) |> parted(left)

  defp off(%Offer{kind: "buy_x_get_y"} = offer, fitting, left, _whole, cart) do
    %{buy_count: buy, get_count: get} = offer
    units = Enum.sum_by(fitting, & &1.quantity)
    cheap = cheapest(fitting, left, div(units, buy + get) * get)

    cheap
    |> Map.values()
    |> total(cart)
    |> Amount.percent(offer.percent || 100)
    |> parted(cheap)
  end

  defp cheapest(fitting, left, count) do
    fitting
    |> Enum.sort_by(& &1.id)
    |> Enum.sort_by(& &1.unit, Amount)
    |> Enum.reduce({%{}, count}, fn line, {found, count} ->
      units = min(count, line.quantity)
      {given(found, line, left[line.id], units), count - units}
    end)
    |> elem(0)
  end

  defp given(found, _line, had, units) when is_nil(had) or units == 0, do: found

  defp given(found, line, had, units) do
    worth = had |> Money.mult!(units) |> Money.div!(line.quantity) |> Amount.round()
    if Money.zero?(worth), do: found, else: Map.put(found, line.id, worth)
  end

  defp fitting(%Offer{product_ids: [], collection_ids: []}, lines), do: lines

  defp fitting(%Offer{product_ids: products, collection_ids: collections}, lines) do
    Enum.filter(lines, fn line ->
      line.product_id in products or Enum.any?(line.collection_ids, &(&1 in collections))
    end)
  end

  defp parted(_money, left) when left == %{}, do: %{}

  defp parted(money, left) do
    {ids, weights} = Enum.unzip(left)

    ids |> Enum.zip(Amount.share(money, weights)) |> Map.new()
  end

  defp held(off, left) do
    for {id, amount} <- off, had = left[id], into: %{} do
      not_below = Enum.max([amount, Money.zero(amount)], Amount)
      {id, Enum.min([not_below, had], Amount)}
    end
  end

  defp total(amounts, %Cart{currency: currency}),
    do: Enum.reduce(amounts, Amount.of(currency, 0), &Money.add!/2)
end
