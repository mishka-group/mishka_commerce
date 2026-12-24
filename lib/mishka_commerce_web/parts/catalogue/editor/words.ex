# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.Editor.Words do
  @moduledoc """
  The choices of the product editor and what each means, the two searches of it, and the sentences beside its cards.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.Kinds
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerceWeb.Design
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.{Draft, Held}

  ## Choices

  @doc "Where the product goes with the save. One that is hidden can stay so."
  @spec states(map()) :: [map()]
  def states(state) do
    hidden = %{
      value: "hidden",
      label: gettext("Hidden"),
      description: gettext("Off the site for now, and not among the drafts.")
    }

    [
      %{
        value: "live",
        label: gettext("Live"),
        description: gettext("On the site. Buyers can find it and buy it.")
      },
      %{
        value: "draft",
        label: gettext("Draft"),
        description: gettext("Only in the admin. Good while texts and photos are not ready.")
      }
    ] ++
      if(match?(%{status: :hidden}, Held.product(state)), do: [hidden], else: []) ++
      if(Held.product(state), do: [archived()], else: [])
  end

  defp archived do
    %{
      value: "archived",
      label: gettext("Archived"),
      description: gettext("Off the site and out of the lists, kept for the orders.")
    }
  end

  @doc "What happens once a variant is sold out."
  @spec sold_out_ways() :: [map()]
  def sold_out_ways do
    [
      %{
        value: "stop",
        label: gettext("Stop selling"),
        description: gettext("Buyers see \"Sold out\".")
      },
      %{
        value: "pre_order",
        label: gettext("Keep selling as a pre-order"),
        description: gettext("Orders come in with the day they ship by.")
      },
      %{
        value: "tell_me",
        label: gettext("Let buyers leave their email"),
        description: gettext("The site shows \"Tell me when it is back\".")
      }
    ]
  end

  @doc "Who chooses the products beside it."
  @spec related_ways() :: [map()]
  def related_ways do
    [
      %{
        value: "shop",
        label: gettext("Chosen by the shop"),
        description: gettext("Bought together, then the same collection.")
      },
      %{
        value: "hand",
        label: gettext("Picked by hand"),
        description: gettext("You choose the products and their order.")
      }
    ]
  end

  @doc "How a set is priced."
  @spec price_ways() :: [map()]
  def price_ways do
    [
      %{
        value: "own",
        label: gettext("Its own price"),
        description: gettext("Typed in the variant above.")
      },
      %{
        value: "parts",
        label: gettext("The sum of its parts, minus a percent"),
        description: gettext("It follows the prices of the parts.")
      }
    ]
  end

  @doc "What the store can sell: the kinds it has on, and the product's own when its plugin is off now."
  @spec kinds(map()) :: [map()]
  def kinds(state) do
    choices = Held.about(state).kinds
    kind = Held.kind(state)

    known =
      for {key, label, summary} <- choices, do: %{value: key, label: label, description: summary}

    if known == [] or List.keymember?(choices, kind, 0),
      do: known,
      else: known ++ [%{value: kind, label: kind, description: gettext("Its plugin is off now.")}]
  end

  @doc "The types the store gave its other products."
  @spec types(map()) :: [{String.t(), String.t()}]
  def types(state), do: Enum.map(Held.about(state).types, &{&1, &1})

  @doc "The collections of the store that a person fills."
  @spec collections(map()) :: [{String.t(), String.t()}]
  def collections(state), do: Held.about(state).collections

  @spec collections?(map()) :: boolean()
  def collections?(state), do: collections(state) != []

  @doc "Which of them the product is in."
  @spec in_collections(map() | nil) :: [String.t()]
  def in_collections(%{collections: collections}) when is_list(collections),
    do: for(%{id: id, kind: :hand} <- collections, do: id)

  def in_collections(_not_read), do: []

  @doc """
  What was changed from `before` to `mine`, done to `now`: a collection somebody else put the product in meanwhile, or took it
  out of, stays as they left it.
  """
  @spec together([String.t()], [String.t()], [String.t()]) :: [String.t()]
  def together(mine, before, now), do: Enum.uniq(now ++ (mine -- before)) -- (before -- mine)

  @doc "Whether a person picks the products beside it."
  @spec by_hand?(map()) :: boolean()
  def by_hand?(state), do: Held.text(state, :related_way) == "hand"

  @doc "Whether it goes in a parcel: the built-in kind."
  @spec goods?(map()) :: boolean()
  def goods?(state), do: Held.kind(state) == Kinds.physical()

  ## Searches

  @doc "The variants that can be a part of this set: of another product that is no set itself and is not put away."
  @spec parts_to_add(Ash.Query.t(), map()) :: Ash.Query.t()
  def parts_to_add(query, state) do
    taken = keys(state, "parts")

    query
    |> not_itself(:product_id, state)
    |> Ash.Query.filter(id not in ^taken and product.status != :archived and not product.is_set)
    |> Ash.Query.load([:listed])
    |> Ash.Query.sort([:product_id, :position])
  end

  @doc "The products that can stand beside this one."
  @spec products_to_add(Ash.Query.t(), map()) :: Ash.Query.t()
  def products_to_add(query, state) do
    taken = keys(state, "related")

    query
    |> not_itself(:id, state)
    |> Ash.Query.filter(id not in ^taken and status != :archived)
    |> Ash.Query.load([:listed])
    |> Ash.Query.sort(updated_at: :desc)
  end

  defp keys(state, list), do: Enum.map(Draft.held(state)[list], & &1["key"])

  defp not_itself(query, field, state) do
    case Held.product(state) do
      nil -> query
      %{id: id} when field == :id -> Ash.Query.filter(query, id != ^id)
      %{id: id} -> Ash.Query.filter(query, product_id != ^id)
    end
  end

  @doc "How a variant reads in the search of a part."
  @spec part_label(map()) :: String.t()
  def part_label(%{sku: sku, listed: listed}) do
    Bidi.dotted([Bidi.listed([listed.product, listed.label]), sku])
  end

  @doc "How a product reads in the search of one to show beside it."
  @spec product_label(map()) :: String.t()
  def product_label(%{listed: %{name: name}, status: :live}), do: name || gettext("No name yet")

  def product_label(%{listed: %{name: name}, status: status}),
    do: "#{name || gettext("No name yet")} · #{Design.entry(:product, status).label}"

  ## Sentences

  @doc "What stands under \"Photos\"."
  @spec photos(map()) :: String.t()
  def photos(state) do
    case length(Draft.held(state)["photos"]) do
      0 ->
        gettext("No photo yet. A product needs one before it can go live.")

      count ->
        gettext(
          ".input {$count :number}\n.match $count\none {{{$count} photo. The first one is the main photo: lists, cart and search show it.}}\n* {{{$count} photos. The first one is the main photo: lists, cart and search show it.}}",
          count: count
        )
    end
  end

  @doc "What stands under \"Options and variants\"."
  @spec variants(map()) :: String.t()
  def variants(state) do
    %{"options" => options, "variants" => variants} = Draft.held(state)

    if Draft.live(options) == [],
      do: gettext("One variant. Options turn it into several."),
      else:
        gettext("Every combination of the values is one variant: {$count} now.",
          count: length(variants)
        )
  end

  @doc "The line under the variants: their money, and what follows from it."
  @spec money(map()) :: String.t()
  def money(state) do
    case Held.about(state).currency do
      nil ->
        ""

      currency ->
        whole =
          if Amount.places(currency) == 0,
            do: gettext("{$currency} has no decimals.", currency: currency)

        [
          gettext("Prices are in {$currency}, tax is added at checkout.", currency: currency),
          whole
        ]
        |> Enum.reject(&is_nil/1)
        |> Enum.join(" ")
    end
  end

  @doc "What follows from the rule for a variant that is sold out."
  @spec sold_out(map()) :: String.t() | nil
  def sold_out(state) do
    case Held.counted?(state) && Held.text(state, :sold_out_way) do
      false ->
        nil

      "pre_order" ->
        gettext(
          "The button says \"Pre-order\" with the day: {$day}. The orders wait in To ship until the stock is back.",
          day: day(Held.text(state, :pre_order_ship_by))
        )

      "tell_me" ->
        gettext(
          "Buyers leave their email under \"Sold out\". When a batch is received on the Stock page, each of them gets one email."
        )

      _stop ->
        gettext("Nothing is sold that is not on the shelf.")
    end
  end

  defp day(text) do
    case Date.from_iso8601(text) do
      {:ok, day} -> Localized.date(day)
      _not_a_day -> gettext("not picked yet")
    end
  end

  @doc "What stands under the products beside it."
  @spec beside(map()) :: String.t()
  def beside(state) do
    count = length(Draft.held(state)["related"])

    cond do
      not by_hand?(state) ->
        gettext(
          "The list follows the orders by itself: bought together first, then the same collection, then the best sellers."
        )

      count > 0 ->
        gettext("{$count} of 8, shown in this order.", count: count)

      true ->
        gettext("Up to 8 products, shown in the order you add them.")
    end
  end

  @doc "The heads of the two texts the save tells the page of."
  @spec more_to_look_at(non_neg_integer()) :: String.t()
  def more_to_look_at(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{One thing needs a look}}\n* {{{$count} things need a look}}",
      count: count
    )
  end
end
