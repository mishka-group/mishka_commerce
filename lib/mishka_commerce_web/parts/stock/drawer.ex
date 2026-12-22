# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Stock.Drawer do
  @moduledoc """
  What opens over the Stock page: one variant (its numbers, where it is, what it is worth and what last changed) and
  one place (what is in it). Each is read as the person who opened it, when they open it and again when the stock
  changes.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerce.Money
  alias MishkaCommerce.Stock.Helpers.Acting
  alias MishkaCommerce.Stock.{Location, Shelf, StockLevel, StockMove}
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Parts.Stock.{Log, Words}
  alias MishkaCommerceWeb.Shared.{Pages, StoreName}
  alias MishkaCommerceWeb.Templates.Gate

  @catalogue ["admin:dashboard:commerce:catalogue"]
  @latest 6
  @most_of 8
  @numbers [
    :name,
    :to_sell,
    :state,
    :held,
    :on_shelf,
    :pre_ordered,
    :coming,
    :waiting,
    :lasts,
    :is_set,
    :live,
    :sold_lately,
    :sold_out_way
  ]

  @doc "The variant `id` as `user` reads it, or nothing when there is none for them."
  @spec variant(String.t(), map()) :: map() | nil
  def variant(id, user) do
    with {:ok, _id} <- Ecto.UUID.cast(id),
         %Shelf{} = shelf <- shelf(id, user) do
      opts = Acting.opts(user, shelf.site_id)

      %{
        shelf: Gate.open(shelf),
        store: StoreName.of(shelf.site_id),
        currency: MishkaCommerce.public_store_profile!(tenant: shelf.site_id).currency,
        places: if(shelf.is_set, do: [], else: places(id, opts)),
        parts: if(shelf.is_set, do: parts(id, opts), else: []),
        moves: moves(id, opts)
      }
    else
      _none -> nil
    end
  end

  defp shelf(id, %{site_id: site_id} = user) do
    Shelf
    |> Ash.Query.for_read(if(site_id, do: :list, else: :master_list), %{},
      actor: user,
      tenant: site_id
    )
    |> Ash.Query.filter(id == ^id)
    |> Ash.Query.load(@numbers)
    |> Ash.read_one!()
  end

  defp places(id, opts) do
    held = StockLevel |> Ash.Query.filter(variant_id == ^id) |> Ash.read!(opts)
    units = Map.new(held, &{&1.location_id, &1.on_shelf})
    for place <- MishkaCommerce.list_places!(opts), do: {place.name, units[place.id] || 0}
  end

  defp parts(id, opts) do
    %{parts: parts} = Shelf |> Ash.get!(id, opts) |> Ash.load!([:parts], authorize?: false)
    ids = Enum.map(parts, & &1.part_variant_id)

    shelves =
      Shelf
      |> Ash.Query.filter(id in ^ids)
      |> Ash.Query.load([:name, :to_sell])
      |> Ash.read!(opts)
      |> Map.new(&{&1.id, &1})

    for %{part_variant_id: part, quantity: quantity} <- parts, shelf = shelves[part] do
      {quantity, shelf, (shelf.to_sell || 0) >= quantity}
    end
  end

  defp moves(id, opts) do
    StockMove
    |> Ash.Query.for_read(:log, %{variant_id: id}, opts)
    |> Ash.Query.load([:to_place, :by])
    |> Ash.Query.limit(@latest)
    |> Ash.read!()
  end

  @doc "The place `id` as `user` reads it, or nothing when there is none for them."
  @spec place(String.t(), map()) :: map() | nil
  def place(id, %{site_id: site_id} = user) do
    with {:ok, _id} <- Ecto.UUID.cast(id),
         %Location{} = place <- one_place(id, actor: user, tenant: site_id) do
      opts = Acting.opts(user, place.site_id)
      places = MishkaCommerce.list_places!(opts)

      %{
        place: place,
        store: StoreName.of(place.site_id),
        alone?: match?([_one], places),
        share: share(place.units, Enum.sum_by(places, & &1.units)),
        most: most(id, opts)
      }
    else
      _none -> nil
    end
  end

  defp one_place(id, opts) do
    Location
    |> Ash.Query.for_read(if(opts[:tenant], do: :places, else: :master_places), %{}, opts)
    |> Ash.Query.filter(id == ^id)
    |> Ash.read_one!()
  end

  defp share(_units, 0), do: 0.0
  defp share(units, all), do: units / all

  defp most(id, opts) do
    StockLevel
    |> Ash.Query.filter(location_id == ^id and on_shelf > 0)
    |> Ash.Query.sort(on_shelf: :desc)
    |> Ash.Query.limit(@most_of)
    |> Ash.Query.load(shelf: [:name])
    |> Ash.read!(opts)
  end

  ## The head

  @doc "The line under the name of a variant."
  @spec variant_sub(map(), map()) :: String.t()
  def variant_sub(%{shelf: shelf, store: store}, user) do
    Bidi.dotted([
      gettext("One variant of {$product}", product: Words.product(shelf)),
      if(is_nil(user.site_id), do: store)
    ])
  end

  @doc "The line under the title of the window that changes a variant's units."
  @spec change_sub(map()) :: String.t()
  def change_sub(%{held: 0} = shelf),
    do:
      gettext("{$variant} · {$sku} · {$count} to sell now",
        variant: Words.variant(shelf),
        sku: shelf.sku,
        count: Localized.number(shelf.to_sell || 0)
      )

  def change_sub(%{held: held} = shelf),
    do:
      gettext("{$variant} · {$sku} · {$count} to sell now, {$held} more held by open orders",
        variant: Words.variant(shelf),
        sku: shelf.sku,
        count: Localized.number(shelf.to_sell || 0),
        held: Localized.number(held)
      )

  @doc "The chips under it, as the drawer of the UI adapter takes them."
  @spec variant_chips(map()) :: [{atom(), String.t()}]
  def variant_chips(%{shelf: %{state: state, sku: sku}}),
    do: [chip(Design.entry(:stock, state)), {:mute, sku}]

  defp chip(%{tone: :bad, label: label}), do: {:danger, label}
  defp chip(%{tone: tone, label: label}), do: {tone, label}

  @doc "The color of a drawer by the state of its variant."
  @spec tone(map()) :: atom()
  def tone(%{shelf: %{state: :sold_out}}), do: :danger
  def tone(%{shelf: %{state: :low}}), do: :warn
  def tone(_variant), do: :info

  @doc "The page of the variant's product, for whoever keeps the catalogue."
  @spec product_path(map(), map()) :: String.t() | nil
  def product_path(%{shelf: %{product_id: id}}, user) do
    if AccessPermissions.match?(user, %{}, permissions: @catalogue),
      do: Pages.path("/commerce/products/:id", id: id)
  end

  ## One variant

  attr(:variant, :map, required: true, doc: "what `variant/2` read")
  attr(:user, :any, required: true)

  @spec variant_body(map()) :: Phoenix.LiveView.Rendered.t()
  def variant_body(%{variant: %{shelf: shelf}} = assigns) do
    assigns = assign(assigns, shelf: shelf, lasts: shelf |> Words.lasts() |> elem(0))

    ~H"""
    <Components.drawer_section title={gettext("Stock")} testid="commerce-stock-variant-numbers">
      <Components.facts lines>
        <:fact label={gettext("To sell now")}>{Localized.number(@shelf.to_sell || 0)}</:fact>
        <:fact label={gettext("Held by open orders")}>{Localized.number(@shelf.held)}</:fact>
        <:fact :if={@shelf.is_set} label={gettext("On the shelf")}>
          {gettext("Nothing of its own: its parts")}
        </:fact>
        <:fact :if={!@shelf.is_set} label={gettext("On the shelf")}>
          {Localized.number(@shelf.on_shelf)}
        </:fact>
        <:fact :if={@shelf.pre_ordered > 0} label={gettext("Sold ahead")}>
          {Localized.number(@shelf.pre_ordered)}
        </:fact>
        <:fact :if={!@shelf.is_set} label={gettext("On its way")}>
          {(@shelf.coming > 0 && Words.signed(@shelf.coming)) || gettext("nothing")}
        </:fact>
        <:fact label={gettext("Counts as low from")}>{Localized.number(@shelf.low_from)}</:fact>
        <:fact label={gettext("Sold in 30 days")}>
          {Localized.number(max(-@shelf.sold_lately, 0))}
        </:fact>
        <:fact label={gettext("Lasts about")}>{@lasts}</:fact>
        <:fact label={gettext("When sold out")}>
          {sold_out(@shelf.sold_out_way)}
          <.link
            :if={path = product_path(@variant, @user)}
            navigate={"#{path}/edit?at=sold_out"}
            class="font-bold text-[#4f4bcc] no-underline hover:underline"
            data-testid="commerce-stock-sold-out-change"
          >
            {gettext("Change")}
          </.link>
        </:fact>
        <:fact :if={@shelf.waiting > 0} label={gettext("Buyers who wait")}>
          {Localized.number(@shelf.waiting)}
        </:fact>
      </Components.facts>
    </Components.drawer_section>
    <Components.drawer_section
      :if={@shelf.is_set}
      title={gettext("Parts of the set")}
      testid="commerce-stock-variant-parts"
    >
      <Components.facts lines>
        <:fact
          :for={{quantity, part, enough?} <- @variant.parts}
          label={"#{quantity} × #{Words.variant(part)}"}
        >
          <span class={(enough? && "text-[#177a53]") || "text-[#a23a52]"}>
            {gettext("{$count} to sell", count: Localized.number(part.to_sell || 0))}
          </span>
        </:fact>
      </Components.facts>
    </Components.drawer_section>
    <Components.drawer_section
      :if={!@shelf.is_set}
      title={gettext("Where it is")}
      testid="commerce-stock-variant-places"
    >
      <Components.facts :if={match?([_shop, _more | _others], @variant.places)} lines>
        <:fact :for={{name, units} <- @variant.places} label={name}>{Localized.number(units)}</:fact>
      </Components.facts>
      <p
        :if={!match?([_shop, _more | _others], @variant.places)}
        class="m-0 text-xs font-medium text-[#6f6d68]"
      >
        {gettext("All of it is in the one place of the store.")}
      </p>
    </Components.drawer_section>
    <Components.drawer_section title={gettext("Worth")} testid="commerce-stock-variant-worth">
      <Components.facts lines>
        <:fact :if={@shelf.cost_minor} label={gettext("Cost of one")}>
          {money(@shelf.cost_minor, @variant.currency)}
        </:fact>
        <:fact
          :if={@shelf.cost_minor && !@shelf.is_set}
          label={gettext("On the shelf at cost")}
        >
          {money(@shelf.cost_minor * @shelf.on_shelf, @variant.currency)}
        </:fact>
        <:fact :if={@shelf.price_minor} label={gettext("Price")}>
          {money(@shelf.price_minor, @variant.currency)}
        </:fact>
      </Components.facts>
    </Components.drawer_section>
    <Components.drawer_section title={gettext("Latest changes")} testid="commerce-stock-variant-moves">
      <Components.timeline :if={@variant.moves != []} entries={Enum.map(@variant.moves, &line/1)} />
      <p :if={@variant.moves == []} class="m-0 text-xs font-medium text-[#6f6d68]">
        {gettext("No change of stock in the log yet.")}
      </p>
    </Components.drawer_section>
    """
  end

  defp line(move) do
    {label, tone} = Words.kind(move.kind)

    %{
      title: "#{Log.units(move)} · #{label}",
      note: Log.note(move),
      tone: tone,
      icon: "box",
      at: Localized.ago(move.inserted_at)
    }
  end

  defp sold_out(:pre_order), do: gettext("It is sold ahead")
  defp sold_out(:email), do: gettext("Buyers can ask for an email")
  defp sold_out(_stop), do: gettext("It stops selling")

  defp money(minor, currency) do
    {:ok, money} = Money.new(minor, currency)
    Money.format(money)
  end

  ## One place

  @doc "The line under the name of a place."
  @spec place_sub(map()) :: String.t()
  def place_sub(%{place: %{note: note}, store: store}) do
    [note, gettext("A place of {$store}", store: store)]
    |> Bidi.isolated()
    |> Enum.join(". ")
  end

  @doc "The chips under it."
  @spec place_chips(map()) :: [{atom(), String.t()}]
  def place_chips(%{place: %{units: units, main: main?}}) do
    leaves =
      if main?,
        do: gettext("Parcels leave from here"),
        else: gettext("Counts as stock to sell")

    [
      {if(units > 0, do: :ok, else: :mute), Words.units(units)},
      {:mute, leaves}
    ]
  end

  attr(:place, :map, required: true, doc: "what `place/2` read")

  @spec place_body(map()) :: Phoenix.LiveView.Rendered.t()
  def place_body(assigns) do
    ~H"""
    <Components.drawer_section title={gettext("In this place")} testid="commerce-stock-place-numbers">
      <Components.facts lines>
        <:fact label={gettext("Units")}>{Localized.number(@place.place.units)}</:fact>
        <:fact label={gettext("Variants")}>{Localized.number(@place.place.variant_count)}</:fact>
        <:fact label={gettext("Share of what the store holds")}>
          {Localized.number(@place.share, format: :percent)}
        </:fact>
      </Components.facts>
    </Components.drawer_section>
    <Components.drawer_section title={gettext("The most of")} testid="commerce-stock-place-most">
      <Components.facts :if={@place.most != []} lines>
        <:fact :for={level <- @place.most} label={Words.variant(level.shelf)}>
          {Words.units(level.on_shelf)}
        </:fact>
      </Components.facts>
      <p :if={@place.most == []} class="m-0 text-xs font-medium text-[#6f6d68]">
        {gettext("Nothing is here yet. Move stock fills it.")}
      </p>
    </Components.drawer_section>
    <p class="m-0 border-t border-[#f0efea] pt-4 text-xs font-medium text-[#6f6d68]">
      {(@place.place.main &&
          gettext("Units that are in no other place are here, and an order takes from here first.")) ||
        gettext(
          "When the shop runs out of a variant, an order takes it from here. Move stock when you carry boxes to the shelf."
        )}
    </p>
    """
  end
end
