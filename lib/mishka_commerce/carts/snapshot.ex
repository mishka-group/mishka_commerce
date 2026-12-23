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
  ├── items_minor, discount_minor, delivery_minor, tax_minor, credit_minor, total_minor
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
  order, however many parcels it goes in: a parcel has no price of its own for the buyer, whose price is `delivery_minor`.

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
  `credit_minor` needs it, and so does a discount for one segment (`MishkaCommerce.Orders.Taking`).

  ## A discount

  Whatever is off has its reason in `discounts`: without it nothing is off, neither the lines nor the delivery. It is the price of
  these lines, in this currency, and what its `parts` take off is what the lines and the delivery say. So each discount
  is judged again as the order is placed, and its use is counted.

  **The amounts add up**, or it is not built. All of them are of `currency`, in its smallest unit:

    * a line's `total_minor` is `unit_minor` times `quantity`, less its `discount_minor`;
    * `items_minor` is every line before its discount, and `discount_minor` every line's discount: a code on the whole
      cart is shared out over the lines, since the tax and a refund are of a line;
    * `total_minor` is `items_minor` less `discount_minor`, and `delivery_minor`, and `tax_minor` unless `tax_included`,
      less `credit_minor`.
  """

  use GuardedStruct

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.Look
  alias MishkaCommerce.Delivery.Helpers.WholeNumbers
  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Money, as: Old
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
    field :currency, String.t(), enforce: true, validator: {Old, :currency_field}
    field :language, String.t(), derives: "validate(optional=[string, max_len=20])"
    field :email, String.t(), derives: "sanitize(trim) validate(optional=[string, max_len=320])"
    field :customer_id, String.t(), derives: "validate(optional=[uuid])"
    field :customer_name, String.t(), derives: "validate(optional=[string, max_len=200])"

    sub_field :lines, list(struct()), structs: true, authorized_fields: true do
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
      field :unit_minor, integer(), enforce: true, derives: "validate(integer, min_len=0)"
      field :discount_minor, integer(), default: 0, derives: "validate(integer, min_len=0)"
      field :tax_minor, integer(), default: 0, derives: "validate(integer, min_len=0)"
      field :total_minor, integer(), enforce: true, derives: "validate(integer, min_len=0)"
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

      field :price_minor, integer(),
        derives: "validate(optional=[integer, min_len=0])",
        doc: "What the way cost before a discount. What the buyer pays is `delivery_minor` alone."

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

    field :items_minor, integer(), enforce: true, derives: "validate(integer, min_len=0)"
    field :discount_minor, integer(), default: 0, derives: "validate(integer, min_len=0)"
    field :delivery_minor, integer(), default: 0, derives: "validate(integer, min_len=0)"
    field :tax_minor, integer(), default: 0, derives: "validate(integer, min_len=0)"
    field :credit_minor, integer(), default: 0, derives: "validate(integer, min_len=0)"
    field :total_minor, integer(), enforce: true, derives: "validate(integer, min_len=0)"
    field :tax_included, boolean(), default: false, derives: "validate(boolean)"
    field :discount_code, String.t(), derives: "validate(optional=[string, max_len=100])"
    field :discounts, struct(), struct: Applied
    dynamic_field :custom
  end

  @amounts ~w(quantity unit_minor discount_minor tax_minor total_minor items_minor delivery_minor credit_minor)a

  @reasons [:off, :delivery_off]

  @doc false
  def main_validator(%{lines: [%{} | _more] = lines} = given) do
    cond do
      nobody_sends?(given, lines) ->
        wrong(:delivery, "it is needed for what has to be sent")

      not sendable?(given[:delivery], given[:ship_to]) ->
        wrong(:delivery, "it has to be settled for the address it goes to")

      is_integer(given[:credit_minor]) and given[:credit_minor] > 0 and given[:customer_id] == nil ->
        wrong(:customer_id, "store credit is spent by the customer who is named")

      Enum.all?([given | lines], &whole?/1) ->
        added_up(given, lines)

      true ->
        {:ok, given}
    end
  end

  def main_validator(_no_line), do: wrong(:lines, "at least one line")

  defp nobody_sends?(%{delivery: %{}}, _lines), do: false

  defp nobody_sends?(given, lines),
    do:
      Enum.any?(lines, &(Map.get(&1, :delivered) != false)) or minor(given, :delivery_minor) != 0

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

  defp whole?(%{} = amounts) do
    Enum.all?(amounts, fn {name, value} -> name not in @amounts or is_integer(value) end)
  end

  defp whole?(_no_line), do: false

  defp added_up(given, lines) do
    items = Enum.sum_by(lines, &full/1)
    discount = Enum.sum_by(lines, &minor(&1, :discount_minor))

    cond do
      not Enum.all?(lines, &(minor(&1, :total_minor) == full(&1) - minor(&1, :discount_minor))) ->
        wrong(:lines, "a line costs its unit times its quantity, less its discount")

      minor(given, :items_minor) != items ->
        wrong(:items_minor, "the lines before their discounts")

      minor(given, :discount_minor) != discount ->
        wrong(:discount_minor, "the discounts of the lines")

      minor(given, :total_minor) != summed(given) ->
        wrong(:total_minor, "the amounts have to add up to it")

      not reasoned?(given) ->
        wrong(:discounts, "what is off has to be what its discounts take off")

      true ->
        {:ok, given}
    end
  end

  defp reasoned?(%{discounts: %{} = applied} = given) do
    parts = Map.get(applied, :parts) || []
    said = Enum.map(@reasons, &counted(applied, &1))

    taken = [
      Enum.sum_by(parts, &counted(&1, :amount)),
      Enum.sum_by(parts, &counted(&1, :delivery))
    ]

    said == taken and
      said == [minor(given, :discount_minor), off_delivery(given, List.last(said))] and
      Map.get(applied, :currency) == given[:currency] and
      counted(applied, :items) == minor(given, :items_minor)
  end

  defp reasoned?(given), do: minor(given, :discount_minor) == 0 and off_delivery(given, 0) == 0

  defp off_delivery(%{delivery: %{price_minor: price}} = given, _said) when is_integer(price),
    do: price - minor(given, :delivery_minor)

  defp off_delivery(_no_price_kept, said), do: said

  defp full(line), do: minor(line, :unit_minor) * minor(line, :quantity)

  defp summed(given) do
    tax = if given[:tax_included], do: 0, else: minor(given, :tax_minor)

    minor(given, :items_minor) - minor(given, :discount_minor) + minor(given, :delivery_minor) +
      tax -
      minor(given, :credit_minor)
  end

  defp counted(applied, name) do
    case applied |> Map.get(name) |> Amount.held() do
      nil -> 0
      amount -> WholeNumbers.minor(amount)
    end
  end

  defp minor(amounts, name), do: Map.get(amounts, name, 0)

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

  @doc "What the buyer pays."
  @spec total(t()) :: Money.t()
  def total(%__MODULE__{total_minor: minor, currency: currency}), do: Old.at(minor, currency)

  @doc "The tax in it, or on it."
  @spec tax(t()) :: Money.t()
  def tax(%__MODULE__{tax_minor: minor, currency: currency}), do: Old.at(minor, currency)
end
