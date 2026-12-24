# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Orders.OrderForms do
  @moduledoc """
  What the forms of the pages Orders and One order offer: the products on sale, the ways to pay, and what the page of an order handed them
  in their `defaults`.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.{Amount, Pay}
  alias MishkaCommerce.Helpers.{Bidi, FormStore, Shapes}
  alias MishkaCommerceWeb.FieldTypes

  @doc "The variants of live products of the form's store, for the picker."
  @spec sold(Ash.Query.t(), map()) :: Ash.Query.t()
  def sold(query, state) do
    case FormStore.store(state) do
      nil -> Ash.Query.filter(query, false)
      site_id -> on_sale(query, site_id)
    end
  end

  @doc "What of `query` the store `site_id` sells, with what `sold_label/1` says of it."
  @spec on_sale(Ash.Query.t(), String.t()) :: Ash.Query.t()
  def on_sale(query, site_id) do
    [main | _others] = Languages.site(site_id)

    query
    |> Ash.Query.filter(site_id == ^site_id and active and product.status == :live)
    |> Ash.Query.load([:units_left, :options_label, name_in: %{language: main}])
    |> Ash.Query.sort([:product_id, :position])
  end

  @doc "How a variant reads in the picker: with its price and how many are left."
  @spec sold_label(map()) :: String.t()
  def sold_label(variant) do
    Bidi.dotted([
      variant.name_in,
      variant.options_label,
      variant.sku,
      price(variant),
      units_left(variant.units_left)
    ])
  end

  defp price(%{price: nil}), do: gettext("no price yet")
  defp price(%{price: price}), do: Amount.words(price)

  defp units_left(units) when is_integer(units),
    do: gettext("{$count} in stock", count: units)

  defp units_left(_not_counted), do: nil

  @doc "How the goods of a new order reach the buyer."
  @spec sends() :: [map()]
  def sends do
    [
      %{
        label: gettext("Handed over"),
        value: :handed,
        description: gettext("The buyer has it already")
      },
      %{
        label: gettext("Send it"),
        value: :sent,
        description: gettext("By the cheapest way the store has")
      }
    ]
  end

  @doc "Whether the new order is sent."
  @spec sent?(map()) :: boolean()
  def sent?(state), do: to_string(FormStore.value(state, :send)) == "sent"

  @doc "Under the country of a new order."
  @spec country_help(map()) :: String.t()
  def country_help(state) do
    if sent?(state),
      do: gettext("Where the parcel goes."),
      else: gettext("Only the tax needs it. Left empty, it is the store's own.")
  end

  @doc "Whether a tax service of the form's store is asked for a new order."
  @spec taxed?(map()) :: boolean()
  def taxed?(state) do
    case FormStore.store(state) do
      nil -> false
      site_id -> service?(site_id)
    end
  end

  defp service?(site_id), do: not match?({:off, _none}, Pay.Tax.service(site_id))

  @doc "Whether the form asks where the buyer gets a new order: what is sent, and what has a tax."
  @spec placed?(map()) :: boolean()
  def placed?(state), do: sent?(state) or taxed?(state)

  @doc "What a person chooses about the tax of a new order."
  @spec taxes() :: [map()]
  def taxes do
    [
      %{
        label: gettext("As at your checkout"),
        value: :service,
        description: gettext("Your tax service works it out")
      },
      %{
        label: gettext("No tax on this order"),
        value: :none,
        description: gettext("Tax you still owe is paid by you")
      }
    ]
  end

  @doc "Under the question about the tax: the page that says how the tax service does, beside the form, so nothing typed is lost."
  @spec tax_help(map()) :: Phoenix.LiveView.Rendered.t()
  def tax_help(_state) do
    assigns = %{}

    ~H"""
    <a
      href="/admin/dashboard/commerce/tax"
      target="_blank"
      rel="noopener"
      class="font-bold text-[#17161a] underline underline-offset-2"
    >{gettext("See how your tax service does")}</a>
    """
  end

  @doc "Whether the tax service of the store is asked again when `order` changes. One made without tax stays so."
  @spec taxed_again?(struct()) :: boolean()
  def taxed_again?(%{site_id: site_id, tax: tax}),
    do: Shapes.at(tax, :left_out) != true and service?(site_id)

  @doc "Whether the page said that the tax is asked again."
  @spec asked_again?(map()) :: boolean()
  def asked_again?(%{defaults: %{taxed?: taxed?}}), do: taxed?
  def asked_again?(_state), do: false

  @doc "What a person chooses about the tax of an order that changes."
  @spec taxes_again() :: [map()]
  def taxes_again do
    [
      %{
        label: gettext("Work it out again"),
        value: :service,
        description: gettext("Your tax service is asked")
      },
      %{
        label: gettext("As this order was taxed"),
        value: :kept,
        description: gettext("At the same rate as before")
      }
    ]
  end

  @doc "How a new order can be paid in the form's store."
  @spec pays(map()) :: [{String.t(), String.t()}]
  def pays(state) do
    case FormStore.store(state) do
      nil -> []
      site_id -> site_id |> Pay.ways() |> Enum.filter(&(&1.key_set == :live)) |> offered()
    end
  end

  defp offered(ways) do
    {hand, page} = Enum.split_with(ways, & &1.by_hand)

    paid =
      for way <- hand,
          do:
            {gettext("{$way}: you have the money already", way: way.held_label),
             "paid:" <> way.key}

    waits =
      for way <- hand,
          do: {gettext("{$way}: the order waits for the money", way: way.label), way.key}

    link =
      if page != [], do: [{gettext("A payment link you send the buyer"), "link"}], else: []

    paid ++ link ++ waits ++ [{later(ways), "later"}]
  end

  defp later([]),
    do: gettext("Decide later: no way to take real money is on yet, see Payments")

  defp later(_ways), do: gettext("Decide later")

  ## On the page of one order

  @doc "The lines of the order the page handed, each with its id."
  @spec lines(map()) :: [{String.t(), String.t()}]
  def lines(%{defaults: %{lines: lines}}), do: lines
  def lines(_state), do: []

  @doc "The ways the order can be sent, as the page read them."
  @spec deliveries(map()) :: [{String.t(), String.t()}]
  def deliveries(%{defaults: %{deliveries: deliveries}}), do: deliveries
  def deliveries(_state), do: []

  @doc "Whether there is a delivery to choose."
  @spec delivered?(map()) :: boolean()
  def delivered?(state), do: deliveries(state) != []

  @doc "The bounds of the amount of a refund."
  @spec refundable(map()) :: keyword()
  def refundable(%{defaults: %{left: %Money{} = left}} = state),
    do: FieldTypes.Money.options(state, min: :above_zero, max: left)

  def refundable(state), do: FieldTypes.Money.options(state)

  @doc "How much can still go back."
  @spec left(map()) :: String.t() | nil
  def left(%{defaults: %{left: left}}),
    do: gettext("Up to {$left} is left to give back.", left: Amount.words(left))

  def left(_state), do: nil
end
