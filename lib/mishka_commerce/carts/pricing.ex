# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Pricing do
  @moduledoc """
  What a cart comes to at this moment: its goods, what is off, how it can be sent and for how much, the tax and the sum. The page shows it and
  the order is made of it, by the same call, so a buyer never pays another sum than the one they were shown.

      Pricing.of(cart, who, :checkout)

  In the `:cart` the delivery and the tax are not asked for. At the `:checkout` they are, as far as what the buyer wrote lets them:

    * the delivery is the way they picked, else the first there is (`MishkaCommerce.Delivery.offers/2`);
    * the tax is counted once it is known where the goods go. The last answer is kept on the cart, so a page that is loaded again asks no
      service (`MishkaCommerce.Pay.Tax.calculate/3`). A store with no tax service has none.

  `seen` names the sum and all it is made of. A press to pay says which one the buyer looked at.

  It asks plugins, couriers and the tax service, so it raises inside a transaction.
  """

  use GuardedStruct

  require Ash.Query

  alias MishkaCommerce.{Amount, Buyers, Delivery, Offers}
  alias MishkaCommerce.Carts.{Cart, Goods, Places, Rows, Who}
  alias MishkaCommerce.Delivery.Answer
  alias MishkaCommerce.Orders.{Bill, Order}
  alias MishkaCommerce.Pay.{Tax, TaxAnswer}

  guardedstruct do
    field :site_id, String.t(), enforce: true
    field :currency, String.t(), enforce: true
    field :lines, list(), default: [], doc: "Of `MishkaCommerce.Carts.Goods`, all of them."
    field :bought, list(), default: [], doc: "Those that are still sold, with what is off each."
    field :customer, struct(), doc: "The customer of the account that is signed in."
    field :applied, struct(), doc: "`MishkaCommerce.Offers.Applied`."
    field :sent?, boolean(), default: false, doc: "Whether something of it is delivered."
    field :offers, list(), default: [], doc: "The ways it can be sent."
    field :picked, struct(), doc: "The way it is sent, settled or not."
    field :no_way, String.t(), doc: "Why there is no way to send it."
    field :place, map(), doc: "Where the tax is counted for."
    field :tax, struct(), doc: "`MishkaCommerce.Pay.TaxAnswer`."
    field :tax_state, atom(), default: :later, doc: "`:later`, `:none`, `:counted` or `:failed`."
    field :tax_trouble, String.t()
    field :sums, map(), doc: "Of `MishkaCommerce.Orders.Bill.summed/2`."
    field :seen, String.t()
  end

  @doc "What the cart comes to. nil is an empty one."
  @spec of(Cart.t() | nil, Who.t(), :cart | :checkout) :: t()
  def of(nil, who, _depth), do: new(who, [])

  def of(cart, who, depth) do
    lines = Goods.lines(cart.lines, who, cart: cart.id)
    priced = new(who, lines)

    cond do
      priced.bought == [] -> priced
      depth == :cart -> priced |> discounted(cart, who) |> summed()
      true -> priced |> sent(cart, who) |> taxed(cart, who) |> summed()
    end
  end

  @doc "What a code the buyer just wrote does to the cart (`MishkaCommerce.Offers.Applied`). It counts as a try to guess one."
  @spec tried(Cart.t(), Who.t(), String.t()) :: struct()
  def tried(cart, who, code) do
    priced = new(who, Goods.lines(cart.lines, who, cart: cart.id))
    discounted(priced, cart, who, code: code).applied
  end

  defp new(who, lines) do
    bought = Enum.reject(lines, &Goods.gone?/1)

    struct!(__MODULE__,
      site_id: who.site_id,
      currency: who.visitor.charged,
      lines: lines,
      bought: bought,
      customer: who.customer,
      sent?: Enum.any?(bought, & &1.delivered)
    )
  end

  ## Discounts

  defp orders_before(nil), do: 0

  defp orders_before(%{site_id: site_id} = customer) do
    Order
    |> Ash.Query.filter(customer_id in ^Buyers.ids(customer) and not test and state != :ended)
    |> Ash.count!(tenant: site_id, authorize?: false)
  end

  defp discounted(%{bought: bought, customer: customer} = priced, cart, who, tried \\ []) do
    {:ok, asked} =
      Offers.Cart.builder(%{
        currency: priced.currency,
        delivery: priced.picked && priced.picked.price,
        lines:
          for line <- bought do
            line |> Map.take([:unit, :quantity, :product_id]) |> Map.put(:id, line.reference)
          end
      })

    known = [
      code_id: cart.code_id,
      visitor: who.key || Who.name(who),
      address: who.address,
      user: who.user,
      customer: customer,
      orders_before: orders_before(customer)
    ]

    applied = Offers.price(asked, who.site_id, Keyword.merge(known, tried))
    %{priced | applied: applied, bought: Enum.map(bought, &off(&1, applied))}
  end

  defp off(%{reference: reference, unit: unit, quantity: quantity} = line, %{lines: off}) do
    off = off[reference] || Money.zero(unit)
    %{line | discount: off, total: unit |> Money.mult!(quantity) |> Money.sub!(off)}
  end

  ## Delivery

  defp sent(%{sent?: false} = priced, cart, who),
    do: discounted(%{priced | place: Places.written(cart)}, cart, who)

  defp sent(priced, cart, who) do
    priced = discounted(priced, cart, who)
    {:ok, answer} = Delivery.offers(asked(priced.bought, cart, who.site_id))

    picked =
      Enum.find(answer.offers, &(&1.key == cart.delivery_key)) || List.first(answer.offers)

    offered = %{
      priced
      | offers: answer.offers,
        picked: picked,
        no_way: if(answer.offers == [], do: Delivery.why_none(answer)),
        place: place(picked, cart, who.site_id)
    }

    discounted(offered, cart, who)
  end

  defp place(%{kind: :pickup, place: point}, cart, site_id) do
    counter = Places.of_pickup(site_id, point)
    if Places.enough_for_tax?(counter), do: counter, else: Places.written(cart)
  end

  defp place(_sent, cart, _site_id), do: Places.written(cart)

  @doc "Whether the place where it is picked up says enough to count the tax, so the buyer is asked for no address."
  @spec counter_known?(t()) :: boolean()
  def counter_known?(%{picked: %{kind: :pickup, place: point}, site_id: site_id}),
    do: site_id |> Places.of_pickup(point) |> Places.enough_for_tax?()

  def counter_known?(_sent), do: false

  defp asked(lines, cart, site_id) do
    names = [:variant_id, :kind, :quantity, :unit, :discount, :weight_grams, :delivered]

    cart
    |> Places.written()
    |> Map.take([:country, :region, :city, :line1, :line2, :postcode])
    |> Map.merge(%{site_id: site_id, lines: Enum.map(lines, &Map.take(&1, names))})
  end

  @doc "Whether the way it is sent is settled: a price for the address the buyer wrote, and no guess."
  @spec settled?(t()) :: boolean()
  def settled?(%{sent?: false}), do: true
  def settled?(%{picked: nil}), do: false

  def settled?(%{picked: %{estimate: estimate, depends_on: depends_on}}),
    do: not estimate and depends_on == nil

  ## Tax

  defp taxed(priced, cart, who) do
    cond do
      match?({:off, _sentence}, Tax.service(who.site_id)) -> %{priced | tax_state: :none}
      settled?(priced) and Places.enough_for_tax?(priced.place) -> counted(priced, cart, who)
      true -> priced
    end
  end

  defp counted(%{customer: customer} = priced, cart, who) do
    last = kept(cart.tax)

    asked = %{
      cart_id: cart.id,
      currency: priced.currency,
      no_tax: customer != nil and customer.no_tax == true,
      address: Places.as_taxed(priced.place),
      delivery: delivery_price(priced),
      lines:
        for line <- priced.bought do
          line
          |> Map.take([:reference, :quantity])
          |> Map.merge(%{amount: line.total, tax_code: nil})
        end
    }

    case Tax.calculate(who.site_id, asked, last) do
      {:ok, answer} ->
        if answer != last, do: Rows.update!(cart, :system_keep, %{tax: dump(answer)})
        %{priced | tax: answer, tax_state: :counted}

      {:off, _sentence} ->
        %{priced | tax_state: :none}

      {:error, sentence} ->
        %{priced | tax_state: :failed, tax_trouble: sentence}
    end
  end

  defp dump(answer), do: MishkaCommerce.Helpers.Shapes.to_data(answer)

  defp kept(nil), do: nil

  defp kept(%{} = tax) do
    case TaxAnswer.builder(tax) do
      {:ok, answer} -> answer
      {:error, _of_an_older_shape} -> nil
    end
  end

  ## The sum

  @doc "What the buyer pays for the delivery."
  @spec delivery_price(t()) :: Money.t()
  def delivery_price(%{picked: nil, currency: currency}), do: Amount.of(currency, 0)

  def delivery_price(%{picked: picked, applied: applied}),
    do: Amount.left(picked.price, applied.delivery_off)

  @doc "The way it is sent as the order keeps it."
  @spec delivery(t()) :: map() | nil
  def delivery(%{picked: nil}), do: nil
  def delivery(%{picked: picked}), do: Answer.to_snapshot(picked).delivery

  defp summed(%{tax: tax, bought: bought, currency: currency} = priced) do
    taxed = %{
      lines: bought,
      tax_total: if(tax, do: tax.tax, else: Amount.of(currency, 0)),
      tax_included: tax != nil and tax.in_prices
    }

    sums = Bill.summed(taxed, %{delivery_price: delivery_price(priced)})
    priced = %{priced | bought: with_tax(bought, tax), sums: Map.merge(taxed, sums)}
    %{priced | seen: seen(priced)}
  end

  defp with_tax(lines, nil), do: lines

  defp with_tax(lines, tax),
    do: Enum.map(lines, &%{&1 | tax: TaxAnswer.of_line(tax, &1.reference)})

  defp seen(%{sums: sums, picked: picked} = priced) do
    lines =
      for line <- priced.bought, do: {line.reference, line.quantity, Amount.plain(line.unit)}

    amounts =
      for name <- [:discount, :delivery_price, :tax_total, :total],
          do: Amount.plain(Map.fetch!(sums, name))

    digest({priced.currency, lines, amounts, picked && picked.key})
  end

  @doc "A short name for what `term` holds. The same for the same, and it says nothing of it."
  @spec digest(term()) :: String.t()
  def digest(term) do
    :sha256
    |> :crypto.hash(:erlang.term_to_binary(term, [:deterministic]))
    |> binary_part(0, 12)
    |> Base.url_encode64()
  end
end
