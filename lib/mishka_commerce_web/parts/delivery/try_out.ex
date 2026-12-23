# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Delivery.TryOut do
  @moduledoc """
  "Try a cart" of the Shipping page: what a buyer would see at the delivery step, asked of the same call the checkout asks
  (`MishkaCommerce.Delivery.offers/2`). A courier may take a moment, so the page asks away from itself.

  The carts are those a discount is tried on (`MishkaCommerce.Offers.Examples`), of the store's own products with their own
  weights, so a product with no weight shows here before a buyer has it. A store that sells nothing yet gets an example weight.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Catalogue
  alias MishkaCommerce.Delivery
  alias MishkaCommerce.Delivery.{Kinds, Places}
  alias MishkaCommerce.Offers.Examples
  alias MishkaCommerce.Plugin.ProductKind.Sold
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.FieldTypes.Countries
  alias MishkaCommerceWeb.Parts.Catalogue.Margin
  alias MishkaCommerceWeb.Parts.Delivery.Words

  @weight 400
  @abroad 2

  @typedoc "Where a cart is sent. No country is a buyer who did not say one."
  @type place :: %{country: String.t() | nil, postcode: String.t() | nil}

  @typedoc "A cart: how many things are in it, what it comes to, its lines, what it weighs and what has no weight."
  @type cart :: %{
          items: pos_integer(),
          subtotal_minor: non_neg_integer(),
          lines: [map()],
          weight_grams: non_neg_integer(),
          unweighed: [String.t()]
        }

  @doc "The cart of `size`, as the store's products are now."
  @spec cart(String.t(), String.t(), String.t()) :: cart()
  def cart(site_id, currency, size) do
    %{lines: picked} =
      site_id |> Examples.carts(currency) |> Enum.find(&(to_string(&1.key) == size))

    lines = Enum.map(picked, &line/1)
    weighed = Enum.filter(lines, &(&1.delivered and is_integer(&1.weight_grams)))
    unweighed = Enum.filter(lines, &(&1.delivered and is_nil(&1.weight_grams)))

    %{
      items: Enum.sum_by(lines, & &1.quantity),
      subtotal_minor: Enum.sum_by(lines, &(&1.quantity * &1.unit_minor)),
      lines: Enum.map(lines, &Map.delete(&1, :name)),
      weight_grams: Enum.sum_by(weighed, &(&1.quantity * &1.weight_grams)),
      unweighed: unweighed |> Enum.map(& &1.name) |> Enum.uniq()
    }
  end

  defp line(%{variant: nil} = thing) do
    thing
    |> Map.take([:name, :quantity, :unit_minor])
    |> Map.merge(%{weight_grams: @weight, delivered: true})
  end

  defp line(%{variant: %{product: product} = variant} = thing) do
    thing
    |> Map.take([:name, :quantity, :unit_minor])
    |> Map.merge(%{
      variant_id: variant.id,
      kind: product.kind,
      weight_grams: variant.weight_grams,
      delivered: Catalogue.Kinds.needs_delivery?(Sold.of(product, variant))
    })
  end

  @doc "The countries to try: home, two of another zone, and one the store does not deliver to."
  @spec countries([map()], String.t() | nil, [String.t()]) :: [
          %{value: String.t(), label: String.t()}
        ]
  def countries(zones, home, uncovered) do
    abroad =
      zones
      |> Enum.reject(&(home in &1.countries))
      |> Enum.find_value([], fn %{countries: codes} ->
        case codes -- [Places.rest()] do
          [] -> nil
          codes -> Enum.take(codes, @abroad)
        end
      end)

    [home | abroad]
    |> Enum.concat(uncovered |> Kernel.--([home]) |> known() |> Enum.take(1))
    |> Enum.filter(& &1)
    |> Enum.uniq()
    |> Enum.map(&%{value: &1, label: Countries.name(&1)})
  end

  @large ~w(BR MX IN ID EG TR US DE)

  defp known(codes), do: Enum.filter(@large, &(&1 in codes)) ++ codes

  @doc "Makes the cart of `size` and asks the call of the checkout for it, sent to `place`."
  @spec ask(String.t(), String.t(), String.t(), place()) ::
          {:ok, {Delivery.Answer.t(), cart()}} | {:error, term()}
  def ask(site_id, currency, size, place) do
    %{lines: lines} = cart = cart(site_id, currency, size)

    facts =
      place |> Map.take([:country, :postcode]) |> Map.merge(%{site_id: site_id, lines: lines})

    with {:ok, answer} <- Delivery.offers(facts), do: {:ok, {answer, cart}}
  end

  @doc "The sizes of the cart, to pick from."
  @spec sizes() :: [%{value: String.t(), label: String.t()}]
  def sizes do
    [
      %{value: "small", label: gettext("Small")},
      %{value: "usual", label: gettext("Usual")},
      %{value: "big", label: gettext("Big")}
    ]
  end

  attr(:answer, :any,
    required: true,
    doc: "nil while it is asked, `:error`, or the `Delivery.Answer`"
  )

  attr(:cart, :any, required: true, doc: "what `cart/3` made, nil while it is asked")
  attr(:postcode, :string, default: nil)
  attr(:currency, :string, required: true)
  attr(:unit, :atom, required: true)
  attr(:local, :any, default: nil)

  @doc "The delivery step as the buyer sees it, with what is not offered and why."
  @spec step(map()) :: Phoenix.LiveView.Rendered.t()
  def step(assigns) do
    ~H"""
    <div
      class="overflow-hidden rounded-[14px] border border-[#ecebe6]"
      role="status"
      aria-busy={is_nil(@answer) && "true"}
      data-testid="commerce-shipping-try-answer"
    >
      <div class="flex justify-between gap-2.5 border-b border-[#f0efea] bg-[#faf9f6] px-3.5 py-2.5 text-xs font-semibold text-[#5c5a54]">
        <span :if={@cart}>{items(@cart.items)} · {Kinds.amount(@cart.subtotal_minor, @currency)}</span>
        <span :if={@cart} class={Components.mono_font()}>
          {weight(@cart, @unit)}
        </span>
        <span :if={is_nil(@cart)}>{gettext("The cart")}</span>
      </div>
      <p
        :if={is_map(@cart) && @cart.unweighed != []}
        class="m-0 border-b border-[#f0efea] px-3.5 py-2.5 text-[11.5px] font-semibold [overflow-wrap:anywhere] text-[#8a5a12]"
        data-testid="commerce-shipping-try-weightless"
      >
        {gettext("With no weight: {$products}. No price that goes by the weight can be made.",
          products: Localized.list(@cart.unweighed)
        )}
      </p>
      <div :if={is_nil(@answer)} class="p-3.5">
        <div class="mk-skel h-16 w-full rounded"></div>
      </div>
      <p :if={@answer == :error} class="m-0 p-3.5 text-xs font-semibold text-[#a23a52]">
        {gettext("This could not be worked out right now. Try again.")}
      </p>
      <%= if is_map(@answer) do %>
        <ul class="m-0 list-none p-0">
          <li
            :for={{offer, place} <- Enum.with_index(@answer.offers)}
            class="flex items-center gap-[11px] border-b border-[#f0efea] px-3.5 py-[11px]"
            data-testid="commerce-shipping-try-offer"
          >
            <span
              aria-hidden="true"
              class={[
                "box-border size-4 flex-none rounded-full",
                (place == 0 && "border-[5px] border-[#5b57d6]") || "border-[1.5px] border-[#cfccc4]"
              ]}
            ></span>
            <span class="min-w-0 flex-1">
              <span class="block text-[12.5px] font-bold [overflow-wrap:anywhere] text-[#17161a]"><bdi>{offer.name}</bdi></span>
              <span class="block text-[11px] font-medium text-[#6f6d68]">
                {[offer.takes, offer.carrier, near(offer, @local, @unit)]
                |> Enum.reject(&(&1 in [nil, ""]))
                |> Enum.join(" · ")}
              </span>
            </span>
            <span class={[
              "text-[13.5px] font-semibold whitespace-nowrap",
              Components.space_font(),
              (offer.price_minor == 0 && "text-[#177a53]") || "text-[#17161a]"
            ]}>
              {Kinds.amount(offer.price_minor, @currency)}
            </span>
          </li>
          <li
            :for={left <- @answer.left_out}
            class="flex items-center gap-[11px] border-b border-[#f0efea] px-3.5 py-[11px] opacity-80"
            data-testid="commerce-shipping-try-left-out"
          >
            <span class="min-w-0 flex-1">
              <span class="block text-[12.5px] font-bold text-[#5c5a54]"><bdi>{left.name}</bdi></span>
              <span class="block text-[11px] font-medium text-[#6f6d68]">{why(left, @currency)}</span>
            </span>
            <Components.pill entry={Design.pill(:mute, gettext("Not offered"))} />
          </li>
        </ul>
        <div
          :if={@answer.status != :offered}
          class="flex items-start gap-2.5 bg-[#fbeef1] p-3.5 text-xs font-semibold text-[#a23a52]"
          data-testid="commerce-shipping-try-none"
        >
          <Components.glyph name="warn" size={15} />
          <span>{none(@answer)}</span>
        </div>
        <div class="bg-[#faf9f6] px-3.5 py-[9px] text-[11.5px] font-medium text-[#6f6d68]">
          {note(@answer)}
          <span
            :if={@answer.asks_postcode && is_nil(@postcode)}
            data-testid="commerce-shipping-try-ask-postcode"
          >
            {gettext("Something here goes by the postcode: type one to see it.")}
          </span>
        </div>
      <% end %>
    </div>
    """
  end

  defp weight(%{unweighed: []} = cart, unit), do: Margin.weight(cart.weight_grams, unit)
  defp weight(_not_whole, _unit), do: gettext("Weight not known")

  defp items(count) do
    gettext(".input {$count :number}\n.match $count\none {{{$count} item}}\n* {{{$count} items}}",
      count: count
    )
  end

  defp near(%{depends_on: on}, %{} = local, unit) when on in [:postcode, :distance],
    do: gettext("only: {$area}", area: Words.area(local, unit))

  defp near(_offer, _local, _unit), do: nil

  defp why(%{why: :below_smallest, minor: minor}, currency),
    do: gettext("the smallest order is {$amount}", amount: Kinds.amount(minor, currency))

  defp why(%{why: :outside}, _currency), do: gettext("the address is outside its area")
  defp why(%{why: :slow}, _currency), do: gettext("it did not answer in time")
  defp why(%{why: :refused}, _currency), do: gettext("it does not take this parcel")
  defp why(%{why: :off}, _currency), do: gettext("its plugin is off or not connected")
  defp why(%{why: :no_weight}, _currency), do: gettext("something in the cart has no weight")
  defp why(%{why: :needs_address}, _currency), do: gettext("it needs more of the address")

  defp why(%{why: :not_measured}, _currency),
    do: gettext("nothing measured how far the buyer is")

  defp why(%{why: :wrong_answer, detail: part}, _currency) when is_binary(part),
    do: gettext("its answer was no price: {$part} is wrong", part: part)

  defp why(%{why: :wrong_answer}, _currency), do: gettext("its answer was no price")
  defp why(_failed, _currency), do: gettext("it does not work right now")

  defp none(%{status: :nothing_to_send}),
    do: gettext("Nothing in this cart goes in a parcel, so no delivery is asked for.")

  defp none(%{status: :zone_paused, zone: %{name: zone}} = answer) do
    gettext("The zone {$zone} is paused. The buyer reads: \"{$words}\"",
      zone: zone,
      words: Localized.unmark(Delivery.why_none(answer))
    )
  end

  defp none(%{status: :no_rate, zone: %{name: zone}}) do
    gettext(
      "The zone {$zone} has no rate that is offered, so this buyer cannot finish the checkout.",
      zone: zone
    )
  end

  defp none(%{country: country} = answer) do
    gettext("{$country} is in no zone. The buyer reads: \"{$words}\"",
      country: country && Countries.name(country),
      words: Localized.unmark(Delivery.why_none(answer))
    )
  end

  defp note(%{status: :offered, zone: %{name: zone}}),
    do: gettext("Zone: {$zone}. The first one is picked for the buyer.", zone: zone)

  defp note(%{status: :offered}), do: gettext("The first one is picked for the buyer.")
  defp note(%{status: :nothing_to_send}), do: gettext("The buyer skips the delivery step.")
  defp note(%{status: :zone_paused}), do: gettext("Let the zone deliver again on its page.")
  defp note(%{status: :no_rate}), do: gettext("Offer a rate of the zone, or add one.")
  defp note(_no_zone), do: gettext("Add the country to a zone to deliver there.")
end
