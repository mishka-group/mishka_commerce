# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Shown do
  @moduledoc """
  A cart as its blocks draw it: every amount in the words of the reader, every sentence said, nothing left to work out. It is one map for all the
  blocks of a page, so they never show two sums (`MishkaCommerce.Carts.Blocks`).

  No number a buyer could use against the store is in it: a line there is too little of says so and not how many are left. The amounts are in the
  currency the store charges in, also for who read the shop in another one: it is what will be paid.
  """

  use GuardedStruct

  alias MishkaCommerce.{Amount, Carts, Delivery, Pay, Settings}
  alias MishkaCommerce.Carts.{Cart, Form, Goods, Places, Pricing, Who, Words}
  alias MishkaCommerce.Storefront.{Address, Visitor}

  guardedstruct do
    field :depth, atom(), default: :cart, derives: "validate(enum=Atom[cart::checkout])"
    field :units, integer(), default: 0
    field :empty, boolean(), default: true

    sub_field :lines, list(struct()), structs: true, default: [] do
      field :id, String.t(), enforce: true, doc: "The id of the variant."
      field :name, String.t(), enforce: true
      field :options, String.t()
      field :href, String.t()
      field :look, struct()
      field :quantity, integer(), enforce: true
      field :fewer, integer(), default: 0
      field :more, integer(), default: 0
      field :each, String.t(), doc: "What one costs, when there are several."
      field :total, String.t()
      field :before, String.t(), doc: "What the line costs without its discount."
      field :told, String.t(), doc: "That its price changed."
      field :trouble, String.t(), doc: "Why it cannot be bought."
    end

    sub_field :sums, list(struct()), structs: true, default: [] do
      field :key, String.t(), enforce: true
      field :label, String.t(), enforce: true
      field :text, String.t(), enforce: true
    end

    field :total, String.t()

    field :charged, String.t(),
      doc: "Which currency is charged, for who read the prices in another one."

    field :total_later, boolean(),
      default: false,
      doc: "Whether the delivery or a tax is still to come."

    field :code, String.t(), doc: "The code that is on the cart."
    field :code_why, String.t(), doc: "Why it does not count."
    field :delivery_free_from, String.t(), doc: "How much more makes the delivery free."
    field :seen, String.t()

    sub_field :form, struct() do
      field :kind, atom(),
        enforce: true,
        doc:
          "What an address is asked for: `:parcel`, `:pickup`, `:pickup_tax`, `:tax` or `:none`."

      field :email, String.t()
      field :phone, String.t()
      field :note, String.t()
      field :news, boolean(), default: false
      field :terms, boolean(), default: false
      field :place, map(), default: %{}
      field :fields, list(), default: []
      field :countries, list(), default: []

      field :asks, map(),
        enforce: true,
        doc: "What the store asks for (`MishkaCommerce.Carts.Form.rules/1`)."

      field :signed_in, boolean(), default: false
      field :sign_in, String.t(), doc: "Where to, for a store that sells to accounts alone."
    end

    sub_field :ways, list(struct()), structs: true, default: [], doc: "How it can be sent." do
      field :key, String.t(), enforce: true
      field :name, String.t(), enforce: true
      field :takes, String.t()
      field :price, String.t(), enforce: true
      field :where, String.t()
      field :hours, String.t()
      field :picked, boolean(), default: false
    end

    field :no_way, String.t()

    sub_field :pay_ways, list(struct()), structs: true, default: [] do
      field :key, String.t(), enforce: true
      field :label, String.t(), enforce: true
      field :told, String.t()

      field :at_the_door, boolean(),
        default: false,
        doc: "Whether it is paid as the buyer gets the order."
    end

    field :pay_label, String.t()
    field :wrong, map(), default: %{}, doc: "A sentence for each field that is wrong."
    field :all, boolean(), default: false, doc: "Whether what lacks is said too."
    field :paused, String.t(), doc: "Why nothing can be bought now."
    field :trouble, String.t(), doc: "What stands in the way of paying."
    field :cart_href, String.t()
    field :checkout_href, String.t()
    field :shop_href, String.t()
    field :said, String.t(), doc: "What the last press did, for the eye and for a screen reader."
    field :by, String.t(), doc: "The block that was pressed, which is the one that says it."

    field :nth, String.t(),
      default: "0",
      doc: "Another one each time something is said, so it is read out again."

    field :free, boolean(), default: false, doc: "Whether it costs nothing."
    field :tone, atom(), default: :plain, derives: "validate(enum=Atom[plain::good::bad])"
  end

  @doc "The cart of `who` as it is priced. `opts`: `depth:`, `all:`, `said:` and `tone:`."
  @spec of(Cart.t() | nil, Pricing.t(), Who.t(), keyword()) :: t()
  def of(cart, %Pricing{} = priced, %Who{visitor: visitor} = who, opts) do
    depth = Keyword.get(opts, :depth, :cart)
    paused = Carts.paused(who.site_id)

    shown =
      %{
        depth: depth,
        units: Enum.sum_by(priced.lines, & &1.quantity),
        empty: priced.lines == [],
        lines: Enum.map(priced.lines, &line/1),
        paused: paused,
        charged: charged(visitor),
        cart_href: Address.page(visitor, "commerce:cart"),
        checkout_href: Address.page(visitor, "commerce:checkout"),
        shop_href: Address.page(visitor, "commerce:shop"),
        said: opts[:said],
        nth:
          if(opts[:said], do: Integer.to_string(System.unique_integer([:positive])), else: "0"),
        tone: Keyword.get(opts, :tone, :plain)
      }
      |> Map.merge(summed(priced, cart, depth))
      |> Map.merge(if(depth == :checkout, do: checkout(cart, priced, who, opts), else: %{}))
      |> Map.reject(fn {_name, value} -> is_nil(value) end)
      |> built()

    %{shown | trouble: shown.trouble || paused || trouble(priced)}
  end

  @doc "An empty cart for who can have none: a preview, the page builder, a browser that keeps no cookies. nil on a site that is no store."
  @spec none(Visitor.t() | nil) :: t() | nil
  def none(nil), do: nil

  def none(%Visitor{site_id: site_id} = visitor) do
    built(
      %{
        paused: Carts.paused(site_id),
        shop_href: Address.page(visitor, "commerce:shop")
      }
      |> Map.reject(fn {_name, value} -> is_nil(value) end)
    )
  end

  defp built(facts) do
    {:ok, shown} = builder(facts)
    shown
  end

  defp trouble(%{lines: lines}),
    do: if(Enum.any?(lines, & &1.trouble), do: Words.said(:look_lines))

  defp line(line) do
    base = %{
      id: line.variant_id,
      name: line.name,
      quantity: line.quantity,
      fewer: line.quantity - 1,
      more: line.quantity + 1,
      trouble: line.trouble,
      options: line.variant_name,
      href: line.href,
      look: line.look
    }

    base
    |> Map.merge(if(Goods.gone?(line), do: %{}, else: costs(line)))
    |> Map.reject(fn {_name, value} -> is_nil(value) end)
  end

  defp costs(%{unit: unit, quantity: quantity, total: total, was: was} = line) do
    %{
      each: if(quantity > 1, do: Amount.words(unit)),
      total: Amount.words(total),
      before:
        if(Money.positive?(line.discount), do: unit |> Money.mult!(quantity) |> Amount.words()),
      told: was && Words.said(:was, before: Amount.words(was), now: Amount.words(unit))
    }
  end

  ## The sum

  defp summed(%{sums: nil}, _cart, _depth), do: %{}

  defp summed(%{sums: sums, applied: applied} = priced, cart, depth) do
    %{
      sums: rows(priced, depth),
      total: Amount.words(sums.total),
      free: Money.zero?(sums.total),
      total_later: later?(priced, depth),
      seen: priced.seen,
      code: cart.code,
      code_why: cart.code && applied.why_not && applied.why_not.sentence,
      delivery_free_from: free_from(priced)
    }
  end

  defp charged(%Visitor{currency: same, charged: same}), do: nil

  defp charged(%Visitor{charged: currency, site_id: site_id}) do
    if Settings.get("commerce.languages.say_charged", site_id),
      do: Words.said(:charged, currency: currency)
  end

  defp later?(%{sent?: sent?}, :cart), do: sent?

  defp later?(priced, :checkout),
    do: not Pricing.settled?(priced) or priced.tax_state in [:later, :failed]

  defp free_from(%{sent?: false}), do: nil
  defp free_from(%{picked: %{kind: :pickup}}), do: nil

  defp free_from(%{sums: %{items: items, discount: discount}, site_id: site_id}) do
    %{missing: missing} =
      Delivery.promise(%{site_id: site_id, subtotal: Amount.left(items, discount)})

    if missing && Money.positive?(missing), do: Amount.words(missing)
  end

  defp rows(%{sums: sums} = priced, depth) do
    [
      {:items, Amount.words(sums.items)},
      discount(sums.discount),
      delivery(priced, depth),
      tax(priced, depth)
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.map(fn {key, text} -> %{key: to_string(key), label: Words.said(key), text: text} end)
  end

  defp discount(off) do
    if Money.positive?(off) do
      off = Money.mult!(off, -1)
      {:discount, Amount.words(off)}
    end
  end

  defp delivery(%{sent?: false}, _depth), do: nil
  defp delivery(_priced, :cart), do: {:delivery, Words.said(:later)}
  defp delivery(%{picked: nil}, :checkout), do: {:delivery, Words.said(:by_address)}

  defp delivery(priced, :checkout) do
    price = priced |> Pricing.delivery_price() |> price()

    {:delivery, if(Pricing.settled?(priced), do: price, else: Words.said(:from, price: price))}
  end

  defp tax(_priced, :cart), do: nil
  defp tax(%{tax_state: :none}, _depth), do: nil

  defp tax(%{tax_state: :counted, tax: tax}, _depth),
    do: {if(tax.in_prices, do: :tax_in, else: :tax), Amount.words(tax.tax)}

  defp tax(_not_known_yet, _depth), do: {:tax, Words.said(:by_address)}

  defp price(amount),
    do: if(Money.zero?(amount), do: Words.said(:free), else: Amount.words(amount))

  ## The checkout

  defp checkout(nil, _priced, _who, _opts), do: %{}

  defp checkout(cart, priced, %{site_id: site_id} = who, opts) do
    rules = Form.rules(site_id)
    kind = kind(priced)
    how = if opts[:all], do: :all, else: :typed

    %{
      form: form(cart, who, rules, kind),
      ways: ways(priced),
      no_way: priced.no_way,
      pay_ways: pay_ways(priced, site_id),
      pay_label: pay_label(priced),
      wrong: Form.wrong(cart, rules, kind, how),
      all: opts[:all] == true,
      trouble: priced.tax_trouble || priced.no_way
    }
  end

  @doc "What an address is asked for: a parcel, who comes for a pickup, the same and the tax of it, a tax of what is never sent, or nothing."
  @spec kind(Pricing.t()) :: Places.kind() | :none
  def kind(%{sent?: true, tax_state: state, picked: %{kind: :pickup}} = priced),
    do: if(state == :none or Pricing.counter_known?(priced), do: :pickup, else: :pickup_tax)

  def kind(%{sent?: true}), do: :parcel
  def kind(%{tax_state: :none}), do: :none
  def kind(_taxed), do: :tax

  defp form(cart, who, rules, kind) do
    place = Places.written(cart)
    asked = if kind == :pickup_tax, do: :parcel, else: kind

    %{
      kind: kind,
      email: cart.email,
      phone: cart.phone,
      note: cart.note,
      news: cart.agreed_to != nil,
      terms: cart.terms_at != nil,
      place: place,
      fields: if(kind == :none, do: [], else: Places.fields(place[:country], kind)),
      countries:
        if(asked in [:none, :pickup], do: [], else: Places.countries(who.site_id, asked)),
      asks: rules,
      signed_in: who.user != nil,
      sign_in: if(who.user == nil and not rules.guest, do: "/auth")
    }
  end

  defp ways(%{offers: offers, picked: picked}) do
    for offer <- offers do
      price = price(offer.price)
      settled? = not offer.estimate and offer.depends_on == nil

      %{
        key: offer.key,
        name: offer.name,
        takes: offer.takes,
        price: if(settled?, do: price, else: Words.said(:from, price: price)),
        where: offer.place && offer.place.address,
        hours: offer.place && offer.place.hours,
        picked: picked != nil and offer.key == picked.key
      }
      |> Map.reject(fn {_name, value} -> value in [nil, ""] end)
    end
  end

  defp pay_ways(%{sums: %{total: total}} = priced, site_id) do
    ways =
      if Money.zero?(total),
        do: [],
        else: Pay.ways(site_id, %{total: total, delivery: Pricing.delivery(priced)})

    for way <- ways do
      Map.reject(
        %{
          key: way.key,
          label: way.label,
          told: way.buyer_text || way.summary,
          at_the_door: Pay.Ways.at_the_door?(way.key)
        },
        fn {_name, value} -> is_nil(value) end
      )
    end
  end

  defp pay_label(%{sums: %{total: total}} = priced) do
    cond do
      Money.zero?(total) -> Words.said(:order)
      later?(priced, :checkout) -> nil
      true -> Words.said(:pay, total: Amount.words(total))
    end
  end
end
