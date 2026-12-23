# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Facts do
  @moduledoc """
  Reads what `MishkaCommerce.Offers.Apply` judges: the store's automatic discounts and the typed code, each as an
  `MishkaCommerce.Offers.Offer` with what is true of this buyer.

  Who the buyer is decides three things (`t:buyer/0`), and somebody the shop does not know yet is judged as a new one:

    * a discount for a segment is theirs while they are in it at this moment (`MishkaCommerce.Buyers.Segments`);
      a segment that is gone is nobody's;
    * once for each buyer counts the uses of every row the person has in the store (`MishkaCommerce.Buyers.ids/1`),
      so by their email. The use of a customer who was named counts for whoever is named, and the use of an email somebody only typed
      for whoever types it again: a stranger uses up nothing of the person whose email they typed;
    * a first order is one with no order before it, which the caller counts.

  A kind whose plugin is off gives nothing, as a code the store does not have.
  """

  require Ash.Query

  alias MishkaCommerce.Buyers
  alias MishkaCommerce.Buyers.{Customer, Segments}
  alias MishkaCommerce.Catalogue.Collections
  alias MishkaCommerce.Offers.{Cart, Codes, Discount, DiscountCode, DiscountUse, Kinds, Offer}

  @doc "The cart with the collections of each line that came without them, as they are at this moment."
  @spec gathered(Cart.t(), String.t()) :: Cart.t()
  def gathered(%Cart{lines: lines} = cart, site_id) do
    ids =
      for %{product_id: id, collection_ids: []} when is_binary(id) <- lines, uniq: true, do: id

    found = Collections.ids_of(ids, site_id)
    %{cart | lines: Enum.map(lines, &in_collections(&1, found))}
  end

  defp in_collections(%{collection_ids: []} = line, found),
    do: %{line | collection_ids: Map.get(found, line.product_id, [])}

  defp in_collections(line, _found), do: line

  @doc "The offers every cart of the store gets by itself, for this buyer."
  @spec automatic(buyer()) :: [Offer.t()]
  def automatic({site_id, _customer, _before, _named} = buyer) do
    found =
      Discount
      |> Ash.Query.for_read(:system_automatic, %{}, tenant: site_id, authorize?: false)
      |> Ash.Query.load([:state, :segment])
      |> Ash.read!()

    used = used(Enum.filter(found, & &1.once_per_customer), buyer)
    found |> Enum.map(&offer(&1, nil, buyer, used)) |> Enum.reject(&is_nil/1)
  end

  @typedoc """
  Whose price it is: the store, the customer when there is one, how many orders they have placed, and whether the shop knows that
  it is them (true) or found them by an email somebody typed (false).
  """
  @type buyer :: {String.t(), Customer.t() | nil, non_neg_integer(), boolean()}

  @doc "The offer of a typed code, or `:unknown`."
  @spec of_code(String.t(), buyer()) :: Offer.t() | :unknown
  def of_code(text, {site_id, _customer, _before, _named} = buyer) do
    with code when is_binary(code) <- Codes.read(text),
         true <- String.length(code) <= 40 do
      code |> Codes.find(site_id) |> of_row(buyer)
    else
      _none -> :unknown
    end
  end

  @doc "The offer of a code by its id, as a cart keeps it, or `:unknown`."
  @spec of_kept(String.t(), buyer()) :: Offer.t() | :unknown
  def of_kept(code_id, {site_id, _customer, _before, _named} = buyer) do
    DiscountCode
    |> Ash.Query.filter(id == ^code_id and is_nil(retired_at))
    |> Ash.Query.load(discount: [:state, :segment])
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> of_row(buyer)
  end

  defp of_row(%{discount: %{removed_at: nil} = discount} = row, buyer),
    do: offer(discount, row, buyer, used(once(discount), buyer)) || :unknown

  defp of_row(_none, _buyer), do: :unknown

  @doc """
  The offer of a discount as it is now, judged for the buyer of an order that is being placed, with the code it used.
  `:unknown` when its plugin is off or the code is gone. The caller holds the rows of both.
  """
  @spec of_order(struct(), String.t() | nil, buyer()) :: Offer.t() | :unknown
  def of_order(%Discount{site_id: site_id} = discount, code_id, buyer) do
    discount = Ash.load!(discount, [:segment], tenant: site_id, authorize?: false)
    used = used(once(discount), buyer)

    case {discount.automatic, code_of(discount, code_id)} do
      {true, _no_code} -> offer(discount, nil, buyer, used) || :unknown
      {false, nil} -> :unknown
      {false, code} -> offer(discount, code, buyer, used) || :unknown
    end
  end

  defp once(%{once_per_customer: true} = discount), do: [discount]
  defp once(_as_often_as_they_like), do: []

  defp code_of(_discount, nil), do: nil

  defp code_of(%{id: id, site_id: site_id}, code_id) do
    DiscountCode
    |> Ash.Query.filter(id == ^code_id and discount_id == ^id and is_nil(retired_at))
    |> Ash.read_one!(tenant: site_id, authorize?: false)
  end

  @doc "The offer of a discount as it is, whoever the buyer: for the seller's own preview."
  @spec of_discount(struct(), String.t() | nil) :: Offer.t() | nil
  def of_discount(%Discount{kind: kind, site_id: site_id} = discount, code \\ nil) do
    case Kinds.plugin(kind, site_id) do
      {:ok, plugin} -> made(discount, plugin, code: code)
      :error -> nil
    end
  end

  defp offer(%{kind: kind, site_id: site_id} = discount, code, buyer, used) do
    case Kinds.plugin(kind, site_id) do
      {:ok, plugin} ->
        made(discount, plugin,
          code: code && code.code,
          code_id: code && code.id,
          closed: closed(discount, code, buyer, used)
        )

      :error ->
        nil
    end
  end

  defp made(discount, plugin, more) do
    facts =
      discount
      |> Map.take([
        :id,
        :name,
        :kind,
        :state,
        :starts_on,
        :automatic,
        :percent,
        :amount_minor,
        :buy_count,
        :get_count,
        :cart_from_minor,
        :together,
        :product_ids,
        :collection_ids
      ])
      |> Map.merge(Map.new(more))
      |> Map.put(:plugin, plugin)

    {:ok, offer} = facts |> Map.reject(&match?({_key, nil}, &1)) |> Offer.builder()
    %{offer | data: discount.data}
  end

  defp closed(discount, code, {_site_id, customer, orders_before, _named}, used) do
    cond do
      used_up?(code) -> :code_used
      not theirs?(discount, customer) -> :not_yours
      discount.first_order_only and orders_before > 0 -> :not_first
      discount.once_per_customer and discount.id in used -> :used_before
      true -> nil
    end
  end

  defp used_up?(%{limit: limit, uses_count: uses}) when is_integer(limit), do: uses >= limit
  defp used_up?(_no_code_or_no_limit), do: false

  defp theirs?(%{segment_id: nil}, _customer), do: true
  defp theirs?(%{segment: nil}, _customer), do: false
  defp theirs?(_for_a_segment, nil), do: false
  defp theirs?(%{segment: segment}, customer), do: Segments.holds?(segment, customer)

  defp used([], _buyer), do: []
  defp used(_discounts, {_site_id, nil, _before, _named}), do: []

  defp used(discounts, {site_id, customer, _before, named?}) do
    ids = Enum.map(discounts, & &1.id)
    buyers = Buyers.ids(customer)

    DiscountUse
    |> Ash.Query.filter(discount_id in ^ids and customer_id in ^buyers and named == ^named?)
    |> Ash.Query.filter(is_nil(returned_at))
    |> Ash.Query.select([:discount_id])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.map(& &1.discount_id)
    |> Enum.uniq()
  end
end
