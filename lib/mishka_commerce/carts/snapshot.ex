# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Snapshot do
  @moduledoc """
  What is being bought, frozen: each attempt to pay keeps its own (`MishkaCommerce.Pay.Checkout`), and the order is
  written from it, never from the cart as it is by then.

  ```text
  Snapshot
  ├── currency, language
  ├── email, customer_id, customer_name
  ├── lines        what, how many, for how much         (at least one)
  ├── ship_to      where it is sent, or none            (MishkaCommerce.Carts.Snapshot.Place)
  ├── bill_to      where the bill goes, or none
  ├── delivery     the way that was picked, or none
  ├── tax          who counted it, or none              (MishkaCommerce.Pay.checkout/2 writes it)
  ├── items, discount, delivery_price, tax_total, credit, total
  ├── tax_included, discount_code
  ├── discounts    the price with its discounts, or none (MishkaCommerce.Offers.Applied)
  └── custom       a plugin's own, names kept as given
  ```

  A line keeps what its order will say for ever: its picture, its options (`%{"Size" => "250 ml"}`) and what its kind
  keeps for the product and the variant. A cart with a discount gives the answer of `MishkaCommerce.Offers.price/3` as
  `discounts`, since the order writes the uses from it, often without the buyer there.

  **One way in.** The cart, a test and a plugin make one only through `builder/1`, and `of/1` reads the stored one back
  through it, so the same rules hold everywhere. `dump/1` is what is stored.

  ## The delivery

  `delivery` is the one choice of the buyer, with all a parcel needs later: its name, the days it takes, the carrier, the zone, and the
  place it is picked up at with its address and its hours. Rates, zones and places change; this does not. It is one for the
  order, however many parcels it goes in: a parcel has no price of its own for the buyer, whose price is `delivery_price`.

  It is settled before the money is asked for, and what is not known to be settled builds no snapshot:

  | `key` | Needs |
  |---|---|
  | none | that no line is `delivered`, and that nothing is asked for it |
  | `pickup:<id>` | nothing |
  | `rate:<id>`, `carrier:<key>:<service>` | the country of `ship_to` |
  | `local` | the postcode or the street (`line1`). What it still lacks to be priced comes as `depends_on` |
  | any other | is refused |

  A line is `delivered` unless its cart says that it is not: a file, a class. `MishkaCommerce.Catalogue.Kinds.needs_delivery?/1` knows
  it, and a cart that forgets to ask sells nothing without a delivery, rather than a parcel nobody sends.

  An `estimate`, one that still `depends_on` something, and one whose `kind` is not that of its key are refused too.

  ## Whose it is

  `email` is what somebody typed, and proves nothing. `customer_id` says that the shop knows who it is: the customer of the
  account that is signed in, or the one a person of the store picked. A checkout never fills it from a typed email.
  `credit` needs it, and so does a discount for one segment (`MishkaCommerce.Orders.Taking`).

  ## A discount

  Whatever is off has its reason in `discounts`: without it nothing is off, neither the lines nor the delivery. It is the price of
  these lines, in this currency, and what its `parts` take off is what the lines and the delivery say. So each discount
  is judged again as the order is placed, and its use is counted.

  **The amounts add up**, or it is not built. All of them are of `currency` (`MishkaCommerce.Amount`), and one that is left
  out is nothing:

    * a line's `total` is `unit` times `quantity`, less its `discount`;
    * `items` is every line before its discount, and `discount` every line's discount: a code on the whole
      cart is shared out over the lines, since the tax and a refund are of a line;
    * `total` is `items` less `discount`, and `delivery_price`, and `tax_total` unless `tax_included`,
      less `credit`.
  """

  use GuardedStruct

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.Look
  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Offers.Applied

  defmodule Place do
    @moduledoc "An address of an order, with the names of `MishkaCommerce.Buyers.Address`."
    use GuardedStruct

    guardedstruct authorized_fields: true do
      field :name, String.t(), derives: "validate(optional=[string, max_len=200])"
      field :company, String.t(), derives: "validate(optional=[string, max_len=200])"
      field :line1, String.t(), derives: "validate(optional=[string, max_len=200])"
      field :line2, String.t(), derives: "validate(optional=[string, max_len=200])"
      field :city, String.t(), derives: "validate(optional=[string, max_len=120])"
      field :region, String.t(), derives: "validate(optional=[string, max_len=120])"
      field :postcode, String.t(), derives: "validate(optional=[string, max_len=20])"
      field :phone, String.t(), derives: "validate(optional=[string, max_len=40])"

      field :country, String.t(),
        enforce: true,
        derives: "sanitize(trim, upcase) validate(string, regex=^[A-Z]{2}$)"
    end
  end

  guardedstruct authorized_fields: true do
    field :currency, String.t(),
      enforce: true,
      validator: {MishkaCommerce.Helpers.Currencies, :code}

    field :language, String.t(), derives: "validate(optional=[string, max_len=20])"
    field :email, String.t(), derives: "sanitize(trim) validate(optional=[string, max_len=320])"
    field :customer_id, String.t(), derives: "validate(optional=[uuid])"
    field :customer_name, String.t(), derives: "validate(optional=[string, max_len=200])"

    sub_field :lines, list(struct()),
      structs: true,
      authorized_fields: true,
      main_validator: {__MODULE__, :line_validator} do
      field :reference, String.t(),
        enforce: true,
        derives: "validate(string, not_empty, max_len=100)",
        doc: "Names the line in the cart, and its tax in the answer."

      field :product_id, String.t(), derives: "validate(optional=[uuid])"
      field :variant_id, String.t(), derives: "validate(optional=[uuid])"
      field :name, String.t(), enforce: true, derives: "validate(string, not_empty)"
      field :variant_name, String.t(), derives: "validate(optional=[string])"
      field :sku, String.t(), derives: "validate(optional=[string, max_len=120])"
      field :kind, String.t(), derives: "validate(optional=[string, max_len=60])"
      field :quantity, integer(), enforce: true, derives: "validate(integer, min_len=1)"
      field :unit, Money.t(), enforce: true, validator: {MishkaPay.Money, :field}
      field :discount, Money.t(), validator: {MishkaPay.Money, :field}
      field :tax, Money.t(), validator: {MishkaPay.Money, :field}
      field :total, Money.t(), enforce: true, validator: {MishkaPay.Money, :field}
      field :weight_grams, integer(), derives: "validate(optional=[integer, min_len=0])"

      field :delivered, boolean(),
        default: true,
        derives: "validate(boolean)",
        doc: "Whether it has to be sent or picked up. A file has not."

      field :image, String.t(), derives: "validate(optional=[string, max_len=2000])"

      field :look, struct(),
        struct: Look,
        doc:
          "What it is drawn with. A line without one gets the look of its variant as it is sold."

      dynamic_field :option_values
      dynamic_field :product_data
      dynamic_field :variant_data
      dynamic_field :custom
    end

    field :ship_to, struct(), struct: Place
    field :bill_to, struct(), struct: Place

    sub_field :delivery, struct(), authorized_fields: true do
      field :key, String.t(), enforce: true, derives: "validate(string, not_empty, max_len=130)"
      field :name, String.t(), enforce: true, derives: "validate(string, not_empty)"

      field :kind, String.t(),
        derives: "validate(optional=[enum=String[rate::carrier::local::pickup]])"

      field :price, Money.t(),
        validator: {MishkaPay.Money, :field},
        doc: "What the way cost before a discount. What the buyer pays is `delivery_price` alone."

      field :takes, String.t(),
        derives: "validate(optional=[string, max_len=80])",
        doc: "The days it takes, in the words the buyer read."

      field :carrier, String.t(), derives: "validate(optional=[string, max_len=80])"
      field :zone_id, String.t(), derives: "validate(optional=[uuid])"
      field :zone_name, String.t(), derives: "validate(optional=[string, max_len=200])"

      field :ref, String.t(),
        derives: "validate(optional=[string, max_len=200])",
        doc: "What the courier calls the price it gave."

      field :valid_until, String.t(),
        derives: "validate(optional=[string, max_len=40])",
        doc: "Till when the courier holds that price, as ISO 8601."

      field :needs_label, boolean(),
        derives: "validate(optional=[boolean])",
        doc:
          "Whether it goes with a courier's label. A locker or a bike is a `carrier` with none, so the `kind` does not say it."

      field :pickup_point_id, String.t(), derives: "validate(optional=[uuid])"

      sub_field :pickup, struct(), authorized_fields: true do
        field :name, String.t(), derives: "validate(optional=[string, max_len=200])"
        field :address, String.t(), derives: "validate(optional=[string, max_len=400])"
        field :hours, String.t(), derives: "validate(optional=[string, max_len=400])"
      end

      field :estimate, boolean(), default: false, derives: "validate(boolean)"
      field :depends_on, String.t(), derives: "validate(optional=[string, max_len=40])"
      dynamic_field :custom
    end

    sub_field :tax, struct(), authorized_fields: true do
      field :service, String.t(), derives: "validate(optional=[string])"
      field :provider, String.t(), derives: "validate(optional=[string])"
      field :ref, String.t(), derives: "validate(optional=[string])"
      field :free, boolean(), default: false, derives: "validate(boolean)"

      field :left_out, boolean(),
        default: false,
        derives: "validate(boolean)",
        doc: "Whether a person of the store made the order with no tax, and nobody was asked."
    end

    field :items, Money.t(), enforce: true, validator: {MishkaPay.Money, :field}
    field :discount, Money.t(), validator: {MishkaPay.Money, :field}
    field :delivery_price, Money.t(), validator: {MishkaPay.Money, :field}
    field :tax_total, Money.t(), validator: {MishkaPay.Money, :field}
    field :credit, Money.t(), validator: {MishkaPay.Money, :field}
    field :total, Money.t(), enforce: true, validator: {MishkaPay.Money, :field}
    field :tax_included, boolean(), default: false, derives: "validate(boolean)"
    field :discount_code, String.t(), derives: "validate(optional=[string, max_len=100])"
    field :discounts, struct(), struct: Applied
    dynamic_field :custom
  end

  @amounts [:items, :discount, :delivery_price, :tax_total, :credit, :total]
  @of_a_line [:unit, :discount, :tax, :total]

  @doc false
  def main_validator(%{lines: [%{} | _more], currency: "" <> currency} = given) do
    %{lines: lines} = given = whole(given, currency)

    cond do
      nobody_sends?(given) ->
        wrong(:delivery, "it is needed for what has to be sent")

      not sendable?(given[:delivery], given[:ship_to]) ->
        wrong(:delivery, "it has to be settled for the address it goes to")

      Money.positive?(given.credit) and given[:customer_id] == nil ->
        wrong(:customer_id, "store credit is spent by the customer who is named")

      not Enum.all?(amounts(given), &of?(&1, currency)) ->
        wrong(:currency, "every amount is in it")

      true ->
        added_up(given, lines)
    end
  end

  def main_validator(_no_line), do: wrong(:lines, "at least one line")

  @doc false
  def line_validator(line) do
    case amount(line, :unit) do
      %Money{currency: currency} -> {:ok, filled(line, @of_a_line, to_string(currency))}
      nil -> {:ok, line}
    end
  end

  defp whole(%{lines: lines} = given, currency) do
    given
    |> filled(@amounts, currency)
    |> Map.put(:lines, Enum.map(lines, &filled(&1, @of_a_line, currency)))
  end

  defp filled(given, names, currency) do
    Enum.reduce(names, given, fn name, given ->
      Map.put(given, name, amount(given, name) || Amount.of(currency, 0))
    end)
  end

  defp amount(given, name), do: given |> Map.get(name) |> Amount.held()

  defp amounts(%{lines: lines} = given) do
    of_lines = for line <- lines, name <- @of_a_line, do: Map.fetch!(line, name)
    Enum.map(@amounts, &Map.fetch!(given, &1)) ++ [way_price(given[:delivery]) | of_lines]
  end

  defp of?(nil, _currency), do: true
  defp of?(%Money{currency: own}, currency), do: to_string(own) == currency

  defp way_price(%{} = delivery), do: amount(delivery, :price)
  defp way_price(_no_delivery), do: nil

  defp nobody_sends?(%{delivery: %{}}), do: false

  defp nobody_sends?(%{lines: lines, delivery_price: price}),
    do: Enum.any?(lines, &(Map.get(&1, :delivered) != false)) or not Money.zero?(price)

  defp sendable?(nil, _nothing_to_deliver), do: true

  defp sendable?(%{key: "" <> key} = delivery, place) do
    [kind | named] = String.split(key, ":", parts: 2)

    delivery[:depends_on] == nil and delivery[:estimate] in [nil, false] and
      to_string(delivery[:kind] || kind) == kind and goes?(kind, named, place)
  end

  defp sendable?(_no_key, _place), do: false

  defp goes?("pickup", [<<_, _::binary>>], _place), do: true

  defp goes?(kind, [<<_, _::binary>>], place) when kind in ["rate", "carrier"],
    do: said?(place, :country)

  defp goes?("local", [], place), do: said?(place, :postcode) or said?(place, :line1)
  defp goes?(_unknown, _named, _place), do: false

  defp said?(%{} = place, part), do: place |> Map.get(part) |> to_string() |> String.trim() != ""
  defp said?(_nowhere, _part), do: false

  defp added_up(%{currency: currency} = given, lines) do
    cond do
      not Enum.all?(lines, &(&1.total |> Money.add!(&1.discount) |> Amount.same?(full(&1)))) ->
        wrong(:lines, "a line costs its unit times its quantity, less its discount")

      not Amount.same?(given.items, lines |> Enum.map(&full/1) |> Amount.total(currency)) ->
        wrong(:items, "the lines before their discounts")

      not Amount.same?(given.discount, of_all(lines, :discount, currency)) ->
        wrong(:discount, "the discounts of the lines")

      not Amount.same?(given.total, summed(given)) ->
        wrong(:total, "the amounts have to add up to it")

      not reasoned?(given) ->
        wrong(:discounts, "what is off has to be what its discounts take off")

      true ->
        {:ok, given}
    end
  end

  defp full(%{unit: unit, quantity: quantity}), do: Money.mult!(unit, quantity)

  defp of_all(rows, name, currency),
    do: rows |> Enum.map(&(amount(&1, name) || Amount.of(currency, 0))) |> Amount.total(currency)

  defp summed(given) do
    before = given.items |> Money.sub!(given.discount) |> Money.add!(given.delivery_price)
    taxed = if given[:tax_included], do: before, else: Money.add!(before, given.tax_total)
    Money.sub!(taxed, given.credit)
  end

  defp reasoned?(%{discounts: %{currency: currency} = applied, currency: currency} = given) do
    parts = Map.get(applied, :parts) || []
    said = [amount(applied, :off), amount(applied, :delivery_off)]
    taken = [of_all(parts, :amount, currency), of_all(parts, :delivery, currency)]
    given_off = [given.discount, off_delivery(given) || List.last(said)]

    alike?(said, taken) and alike?(said, given_off) and
      Amount.same?(amount(applied, :items), given.items)
  end

  defp reasoned?(%{discounts: %{}}), do: false

  defp reasoned?(given) do
    off = off_delivery(given)
    Money.zero?(given.discount) and (off == nil or Money.zero?(off))
  end

  defp alike?(one, other), do: one |> Enum.zip_with(other, &Amount.same?/2) |> Enum.all?()

  defp off_delivery(%{delivery: delivery, delivery_price: pays}) do
    if price = way_price(delivery), do: Money.sub!(price, pays)
  end

  defp off_delivery(_no_delivery), do: nil

  defp wrong(field, message),
    do: {:error, [%{field: field, action: :main_validator, message: message}]}

  @doc "The snapshot an attempt keeps, or nil for one that pays an order there already is."
  @spec of(%{:snapshot => map(), optional(atom()) => any()}) :: t() | nil
  def of(%{snapshot: kept}) when kept == %{}, do: nil

  def of(%{snapshot: kept}) do
    {:ok, snapshot} = builder(kept)
    snapshot
  end

  @doc "What is stored: plain data, which `of/1` reads back as the same snapshot."
  @spec dump(t()) :: map()
  def dump(%__MODULE__{} = snapshot), do: Shapes.to_data(snapshot)
end
