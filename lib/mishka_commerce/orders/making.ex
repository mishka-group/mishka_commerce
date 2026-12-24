# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Making do
  @moduledoc """
  An order a person of the store makes for a buyer: a sale by phone, at a market, by message.

      {:ok, wanted} = Making.builder(%{id: id, email: "mara@example.com", lines: [%{variant_id: id, quantity: 2}], sent: false, pay: "link"})
      {:ok, %Made{order: order, url: url}} = Making.make(wanted, tenant: site_id, actor: seller)

  Prices, automatic discounts, a code, the delivery and the tax are those of the checkout, and the order is placed by the same path
  (`MishkaCommerce.place_order_by_hand/3`). `id` names the press: sent twice it is one order.

  | `pay` | The money |
  |---|---|
  | `link` | a page of the provider, whose address the seller sends the buyer |
  | the key of a way by hand | is waited for. With `paid: true` the seller has it already |
  | none | nothing is asked for yet. One order asks for it later |

  The order is there before its money is asked for. When a provider does not answer, `trouble` says so, and the page of the order
  offers it again.
  """

  use GuardedStruct
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.{Amount, Buyers, Offers}
  alias MishkaCommerce.Buyers.Customer
  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.Offers.Cart
  alias MishkaCommerce.Orders.{Bill, Order, Paying}
  alias MishkaCommerce.Store.StoreProfile

  guardedstruct authorized_fields: true do
    field :id, String.t(), enforce: true, derives: "validate(uuid)"
    field :email, String.t(), derives: "sanitize(trim) validate(optional=[string, max_len=320])"
    field :name, String.t(), derives: "sanitize(trim) validate(optional=[string, max_len=200])"

    field :customer_id, String.t(),
      doc: "The customer a person picked, never one of a typed email."

    field :code, String.t(), derives: "sanitize(trim) validate(optional=[string, max_len=100])"

    field :sent, boolean(),
      default: true,
      doc: "False when the buyer has it in their hands already."

    field :place, struct(),
      struct: Snapshot.Place,
      doc: "Where it goes, or for what is handed over where that is, which the tax may need."

    field :untaxed, boolean(),
      default: false,
      doc: "True when the person chose to charge no tax, so no service is asked."

    field :delivery, String.t(), doc: "The key of the way it is sent."
    field :pay, String.t(), doc: "`link`, or the key of a way by hand."
    field :paid, boolean(), default: false
    field :back, String.t(), doc: "Where the buyer comes back to from the provider's page."

    sub_field :lines, list(struct()), structs: true, authorized_fields: true, enforce: true do
      field :variant_id, String.t(), enforce: true, derives: "validate(uuid)"

      field :quantity, integer(),
        enforce: true,
        derives: "validate(integer, min_len=1, max_len=999)"
    end
  end

  defmodule Made do
    @moduledoc "The order that was made, the page its buyer pays on, and what stood in the way of its money."
    use GuardedStruct

    guardedstruct do
      field :order, struct(), enforce: true
      field :url, String.t()
      field :trouble, String.t()
    end
  end

  @typedoc "What of the wanted order a refusal is about, for whoever asks to point at it."
  @type about :: :buyer | :lines | :stock | :place | :code | :order

  @typedoc "Why it is not made, in words. `:untaxed` when it is the tax service that does not answer."
  @type refusal :: {:refuse, about(), String.t()} | {:untaxed, String.t()}

  @doc "Makes the order as the person of `opts` (`:tenant`, `:actor`)."
  @spec make(t(), keyword()) :: {:ok, struct()} | refusal() | {:error, term()}
  def make(%__MODULE__{} = wanted, opts) do
    site_id = Keyword.fetch!(opts, :tenant)

    with {:ok, snapshot} <- snapshot(wanted, site_id),
         {:ok, order} <- placed(wanted, snapshot, opts) do
      paid(wanted, order, opts)
    end
  end

  defp placed(%{id: id, pay: pay, paid: paid?}, %{lines: lines} = snapshot, opts) do
    way = if pay != "link", do: pay
    about = %{way: way, paid_before: way != nil and paid?}

    case MishkaCommerce.place_order_by_hand(id, snapshot, about, opts) do
      {:ok, order} -> {:ok, order}
      {:refuse, sentence} -> {:refuse, :order, sentence}
      refused -> lines |> Bill.short(refused, opts[:tenant]) |> about(:stock)
    end
  end

  defp paid(%{pay: nil} = wanted, order, _opts), do: made(wanted, order, %{})

  defp paid(wanted, order, opts) do
    if Money.zero?(order.total),
      do: made(wanted, order, %{}),
      else: asked_for(wanted, order, opts)
  end

  defp asked_for(%{pay: "link"} = wanted, order, _opts) do
    case Paying.ways(order, :link) do
      [way | _others] ->
        case Paying.link(order, way.key, wanted.back) do
          {:ok, %{url: url}} -> made(wanted, order, %{url: url})
          {:error, sentence} -> made(wanted, order, %{trouble: sentence})
        end

      [] ->
        made(wanted, order, %{trouble: no_way()})
    end
  end

  defp asked_for(%{pay: way, paid: paid?} = wanted, order, opts) do
    with {:ok, order} <- Paying.by_hand(order, way),
         {:ok, order} <- if(paid?, do: Paying.came(order, opts), else: {:ok, order}) do
      made(wanted, order, %{})
    else
      {:error, "" <> sentence} -> made(wanted, order, %{trouble: sentence})
      {:error, _error} -> made(wanted, order, %{trouble: not_marked()})
    end
  end

  defp no_way,
    do: gettext("The store has no way to pay on a page. Turn one on under Payments first.")

  defp not_marked,
    do: gettext("It could not be marked as paid. Mark it on the page of the order.")

  defp made(_wanted, order, about), do: Made.builder(Map.put(about, :order, order))

  @doc "What the order will say, worked out as the checkout does it, for `make/2` and for the sum the form shows."
  @spec snapshot(t(), String.t()) :: {:ok, Snapshot.t()} | refusal()
  def snapshot(%__MODULE__{} = wanted, site_id) do
    profile = Ash.read_one!(StoreProfile, tenant: site_id, authorize?: false)
    buyer = buyer(wanted, site_id)
    place = place(wanted, profile)

    with :ok <- wanted |> welcome(buyer, place, site_id) |> about(:buyer),
         {:ok, lines} <- wanted.lines |> together() |> Bill.lines(site_id) |> about(:lines),
         lines = Enum.map(lines, &%{&1 | delivered: &1.delivered and wanted.sent}),
         {:ok, sent} <-
           lines |> Bill.delivery(place, wanted.delivery, site_id) |> about(:place),
         {:ok, applied} <- lines |> priced(sent, wanted, buyer, profile) |> about(:code),
         lines = Enum.map(lines, &off(&1, applied)),
         sent = %{sent | delivery_price: Amount.left(sent.delivery_price, applied.delivery_off)},
         {:ok, taxed} <- taxed(lines, sent, place, buyer, wanted, profile) do
      taxed |> built(sent, applied, place, buyer, wanted, profile) |> about(:place)
    end
  end

  defp about({:refuse, sentence}, what), do: {:refuse, what, sentence}
  defp about(answer, _what), do: answer

  defp welcome(wanted, buyer, place, site_id) do
    email = (buyer && to_string(buyer.email)) || wanted.email

    if Buyers.blocked?(%{email: email, address: place}, site_id),
      do:
        {:refuse,
         gettext(
           "The store blocked this buyer, so no order is made for them. Unblock them on their page under Customers first."
         )},
      else: :ok
  end

  defp together(lines) do
    lines
    |> Enum.group_by(& &1.variant_id, & &1.quantity)
    |> Enum.map(fn {id, each} -> %{variant_id: id, quantity: Enum.sum(each)} end)
    |> Enum.sort_by(fn %{variant_id: id} -> Enum.find_index(lines, &(&1.variant_id == id)) end)
  end

  defp buyer(%{customer_id: "" <> id}, site_id) do
    Customer
    |> Ash.Query.filter(id == ^id and is_nil(erased_at) and is_nil(merged_into_id))
    |> Ash.read_one!(tenant: site_id, authorize?: false)
  end

  defp buyer(_nobody_picked, _site_id), do: nil

  defp place(%{place: %{} = place}, _profile), do: Map.from_struct(place)
  defp place(_handed_over, %{home_country: country}), do: %{country: country}

  defp priced(lines, sent, wanted, buyer, %{currency: currency, site_id: site_id}) do
    {:ok, cart} =
      Cart.builder(%{
        currency: currency,
        delivery: sent.delivery_price,
        lines:
          for line <- lines do
            line
            |> Map.take([:unit, :quantity, :product_id])
            |> Map.put(:id, line.reference)
          end
      })

    applied = Offers.price(cart, site_id, asked(wanted, buyer, site_id))

    case applied.why_not do
      %{told_staff: sentence} when wanted.code != nil -> {:refuse, sentence}
      _counts -> {:ok, applied}
    end
  end

  defp asked(%{code: code}, buyer, site_id) do
    [
      code: code,
      visitor: "staff",
      address: nil,
      customer: buyer,
      named: buyer != nil,
      orders_before: if(buyer, do: before(buyer, site_id), else: 0)
    ]
  end

  defp before(%{id: id}, site_id) do
    Order
    |> Ash.Query.filter(customer_id == ^id and not test and state != :ended)
    |> Ash.count!(tenant: site_id, authorize?: false)
  end

  defp off(%{reference: reference, total: total} = line, %{lines: off}) do
    off = off[reference] || Money.zero(total)
    %{line | discount: off, total: Money.sub!(total, off)}
  end

  defp taxed(lines, sent, place, buyer, %{id: id, untaxed: untaxed?}, %{
         currency: currency,
         site_id: site_id
       }) do
    about = %{
      site_id: site_id,
      id: id,
      currency: currency,
      place: place,
      no_tax: buyer != nil and buyer.no_tax == true,
      delivery_price: sent.delivery_price,
      instead: if(untaxed?, do: :left_out)
    }

    case Bill.tax(lines, about) do
      :off ->
        {:ok, %{lines: lines, tax_total: Amount.of(currency, 0), tax_included: false, tax: nil}}

      answer ->
        answer
    end
  end

  defp bought_by(nil, wanted), do: %{email: wanted.email, customer_name: wanted.name}

  defp bought_by(buyer, wanted) do
    %{
      language: buyer.language,
      email: to_string(buyer.email),
      customer_id: buyer.id,
      customer_name: buyer.name || wanted.name
    }
  end

  defp built(taxed, sent, applied, place, buyer, wanted, profile) do
    sums = Bill.summed(taxed, sent)

    buyer
    |> bought_by(wanted)
    |> Map.merge(%{
      currency: profile.currency,
      lines: taxed.lines,
      ship_to: if(wanted.sent, do: place),
      delivery: sent.delivery,
      tax: taxed.tax,
      tax_included: taxed.tax_included,
      discount_code: wanted.code,
      discounts: if(applied.parts != [], do: applied)
    })
    |> Map.merge(sums)
    |> Map.reject(fn {_name, value} -> value in [nil, ""] end)
    |> Snapshot.builder()
    |> case do
      {:ok, snapshot} ->
        {:ok, snapshot}

      {:error, _wrong} ->
        {:refuse,
         gettext("This order cannot be made as it is. Look at the address and the delivery.")}
    end
  end
end
