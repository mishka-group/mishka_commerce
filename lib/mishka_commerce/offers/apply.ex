# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Apply do
  @moduledoc """
  What the discounts of a cart come to. `apply/2` is pure: it takes the cart and what is on offer, reads
  nothing, writes nothing, and counts in whole numbers of the currency's smallest unit.

      Apply.apply(cart, offered)
      #=> %Applied{items_minor: 4800, off_minor: 480, parts: [%Part{...}], total_minor: 5020}

  ## Which ones count

  One code for an order. Of two automatic discounts on the items the one that saves the buyer more. Two
  discounts count together when each of them allows the other (`together`): `:any` allows every other,
  `:delivery` allows free delivery, `:none` nothing. Of everything that is allowed the buyer gets what saves
  the most; of two that save the same, the one with fewer discounts, so a code is not used for nothing.

  With the store's switch off (`with_free_delivery`), a cart that gets free delivery takes no code.

  ## How much

  The automatic discount first, then the code on what is left of each line, then the delivery. A percent is rounded
  once, on the whole, half up, and then parted over the lines by the largest remainder, so the parts always add up
  to the whole. Nothing goes below zero.

  | Kind | Takes off |
  |---|---|
  | `percent` | that part of the lines it is for |
  | `amount` | the amount, at most the lines it is for |
  | `buy_x_get_y` | for every `buy + get` units it is for, `percent` off `get` units, the cheapest |
  | `free_delivery` | the delivery |
  | a plugin's | what `c:MishkaCommerce.Plugin.DiscountKind.take_off/3` says, each line held to what is left of it |
  """

  alias MishkaCommerce.Money
  alias MishkaCommerce.Offers.{Applied, Cart, Kinds, Offer, Offered, Part, WhyNot}

  @delivery "free_delivery"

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
      |> Enum.max_by(&worth/1)

    %{best | why_not: why_not || left_out(code, best)}
  end

  @doc "Why this offer cannot count for the cart whatever else is in it, or nil when it can."
  @spec why_not(Offer.t(), Cart.t()) :: WhyNot.t() | nil
  def why_not(%Offer{} = offer, %Cart{} = cart), do: why_not(offer, cart, Cart.items(cart))

  @doc """
  Whether what a buyer agreed to still holds: every offer counts for the cart, they still go together, and the store's
  switch allows it. Else which offer does not, and why.
  """
  @spec holds([Offer.t()], Cart.t(), boolean()) :: :ok | {:refused, Offer.t(), WhyNot.t()}
  def holds(offers, %Cart{} = cart, with_free_delivery) do
    refused = Enum.find_value(offers, &refused(&1, why_not(&1, cart)))
    typed = Enum.find(offers, &(not &1.automatic))
    free? = cart.delivery_free or Enum.any?(offers, &(&1.automatic and &1.kind == @delivery))

    cond do
      refused ->
        refused

      typed && free? && not with_free_delivery ->
        refused(typed, WhyNot.new(:free_delivery, typed))

      together?(offers) ->
        :ok

      true ->
        refused(List.last(offers), WhyNot.new(:saves_less, List.last(offers)))
    end
  end

  defp refused(_offer, nil), do: nil
  defp refused(offer, why_not), do: {:refused, offer, why_not}

  defp why_not(%Offer{state: state} = offer, _cart, _items) when state != :on,
    do: WhyNot.new(state, offer)

  defp why_not(%Offer{closed: closed} = offer, _cart, _items) when not is_nil(closed),
    do: WhyNot.new(closed, offer)

  defp why_not(%Offer{refusal: refusal} = offer, _cart, _items) when is_binary(refusal),
    do: WhyNot.new(:refused, offer)

  defp why_not(%Offer{cart_from_minor: from} = offer, cart, items) when items < from,
    do: WhyNot.new(:cart_from, offer, money(from - items, cart.currency))

  defp why_not(offer, cart, _items) do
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
    free? = cart.delivery_free or Enum.any?(automatic, &(&1.kind == @delivery))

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
      Enum.all?(parts, &(&1.kind == @delivery)) -> WhyNot.new(:delivery_saves_more, offer)
      true -> WhyNot.new(:saves_less, offer)
    end
  end

  ## Which go together

  defp sets(automatic, code) do
    {delivery, items} = Enum.split_with(automatic, &(&1.kind == @delivery))

    for one <- [nil | items], two <- Enum.uniq([nil, code]), three <- [nil | delivery] do
      Enum.reject([one, two, three], &is_nil/1)
    end
    |> Enum.filter(&together?/1)
  end

  defp together?([]), do: true

  defp together?([offer | others]),
    do: Enum.all?(others, &(allows?(offer, &1) and allows?(&1, offer))) and together?(others)

  defp allows?(%{together: :any}, _other), do: true
  defp allows?(%{together: :delivery}, %{kind: @delivery}), do: true
  defp allows?(_offer, _other), do: false

  # Free delivery whose price is not known yet still wins over nothing.
  defp worth(%Applied{parts: parts} = applied) do
    unknown? = is_nil(applied.delivery_minor) and Enum.any?(parts, &(&1.kind == @delivery))
    typed = Enum.count(parts, &(not &1.automatic))

    {applied.off_minor + applied.delivery_off_minor, unknown?, -length(parts), -typed}
  end

  ## How much

  defp counted(offers, cart, items) do
    lines = Map.new(cart.lines, &{&1.id, &1.unit_minor * &1.quantity})

    {parts, {left, delivery}} =
      Enum.map_reduce(offers, {lines, cart.delivery_minor}, fn offer, {left, delivery} ->
        part = part(offer, cart, left, delivery)
        off = Map.merge(left, part.lines, fn _id, had, off -> had - off end)
        {part, {off, delivery && delivery - part.delivery_minor}}
      end)

    off = Enum.sum_by(parts, & &1.amount_minor)
    delivery_off = Enum.sum_by(parts, & &1.delivery_minor)
    saved = Map.new(lines, fn {id, was} -> {id, was - Map.fetch!(left, id)} end)

    {:ok, applied} =
      Applied.builder(%{
        currency: cart.currency,
        items_minor: items,
        off_minor: off,
        delivery_minor: delivery,
        delivery_off_minor: delivery_off,
        total_minor: items - off + (delivery || 0)
      })

    # A builder reads its keys as names; these are the lines' own ids.
    %{applied | parts: parts, lines: saved}
  end

  defp part(%Offer{} = offer, cart, left, delivery) do
    lines = taken(offer, cart, left)

    {:ok, part} =
      Part.builder(%{
        discount_id: offer.id,
        code_id: offer.code_id,
        name: offer.name,
        kind: offer.kind,
        automatic: offer.automatic,
        amount_minor: lines |> Map.values() |> Enum.sum(),
        delivery_minor: if(offer.kind == @delivery, do: delivery || 0, else: 0)
      })

    %{part | lines: lines}
  end

  defp taken(%Offer{kind: @delivery}, _cart, _left), do: %{}

  defp taken(offer, cart, left) do
    fitting = fitting(offer, cart.lines)
    left = left |> Map.take(Enum.map(fitting, & &1.id)) |> Map.reject(&match?({_id, 0}, &1))
    whole = left |> Map.values() |> Enum.sum()

    case offer.fixed_minor do
      nil -> offer |> off(fitting, left, whole, cart) |> held(left)
      fixed -> parted(min(fixed, whole), left, cart.currency)
    end
  end

  defp off(%Offer{plugin: plugin} = offer, fitting, left, _whole, cart) when not is_nil(plugin) do
    lines = Enum.map(fitting, &{&1, Map.get(left, &1.id, 0)})
    Kinds.take_off(offer, lines, cart.currency)
  end

  defp off(%Offer{kind: "percent", percent: percent}, _fitting, left, whole, cart) do
    whole |> money(cart.currency) |> Money.percent(percent) |> parted(left)
  end

  defp off(%Offer{kind: "amount", amount_minor: amount}, _fitting, left, whole, cart),
    do: parted(min(amount, whole), left, cart.currency)

  defp off(%Offer{kind: "buy_x_get_y"} = offer, fitting, left, _whole, cart) do
    %{buy_count: buy, get_count: get} = offer
    units = Enum.sum_by(fitting, & &1.quantity)
    cheap = cheapest(fitting, left, div(units, buy + get) * get)
    given = cheap |> Map.values() |> Enum.sum()

    given |> money(cart.currency) |> Money.percent(offer.percent || 100) |> parted(cheap)
  end

  # The price of the `count` cheapest units, by their line: of each line what its units still cost.
  defp cheapest(fitting, left, count) do
    fitting
    |> Enum.sort_by(&{&1.unit_minor, &1.id})
    |> Enum.reduce({%{}, count}, fn line, {found, count} ->
      units = min(count, line.quantity)
      worth = div(Map.get(left, line.id, 0) * units, line.quantity)
      {if(worth > 0, do: Map.put(found, line.id, worth), else: found), count - units}
    end)
    |> elem(0)
  end

  defp fitting(%Offer{product_ids: [], collection_ids: []}, lines), do: lines

  defp fitting(%Offer{product_ids: products, collection_ids: collections}, lines) do
    Enum.filter(lines, fn line ->
      line.product_id in products or Enum.any?(line.collection_ids, &(&1 in collections))
    end)
  end

  defp parted(minor, left, currency), do: minor |> money(currency) |> parted(left)

  defp parted(_money, left) when left == %{}, do: %{}

  defp parted(money, left) do
    {ids, weights} = Enum.unzip(left)

    money
    |> Money.allocate(weights)
    |> Enum.zip_with(ids, fn part, id -> {id, part.minor} end)
    |> Map.new()
  end

  defp held(off, left) do
    for {id, minor} <- off, had = left[id], into: %{}, do: {id, minor |> max(0) |> min(had)}
  end

  defp money(minor, currency) do
    {:ok, money} = Money.new(minor, currency)
    money
  end
end
