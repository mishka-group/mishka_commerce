# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.ProductWords do
  @moduledoc """
  What the page One product says of its product (`MishkaCommerce.Catalogue.ProductSheet`), in words: the pills of its head,
  its banner, the sentences under its cards, its languages and what happened to it.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.Helpers.Stores
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerceWeb.Parts.Catalogue.{Margin, ProductRow, VariantRow}
  alias MishkaCommerceWeb.Shared.{DoneBy, Money}
  alias MishkaCommerceWeb.Templates.Gate

  @doc "What the pill of the stock says, and its tone. Nothing for a product nobody counts."
  @spec stock_pill(map()) :: %{tone: atom(), label: String.t()} | nil
  def stock_pill(%{listed: %{units: nil}}), do: nil

  def stock_pill(%{listed: %{units: units, shelves: states}}) do
    all = length(states)

    case Enum.frequencies(states) do
      %{sold_out: ^all} ->
        %{tone: :bad, label: gettext("Sold out")}

      %{sold_out: out} ->
        %{tone: :warn, label: gettext("{$count} of {$all} sold out", count: out, all: all)}

      %{low: low} ->
        %{tone: :warn, label: gettext("{$count} low", count: low)}

      _in_stock ->
        %{tone: :ok, label: ProductRow.to_sell(units)}
    end
  end

  @doc "The line across the page while the product needs one, or nothing: `kind` says which button goes with it."
  @spec banner(map()) :: map() | nil
  def banner(%{status: :archived}) do
    %{
      kind: :archived,
      tone: :mute,
      icon: "inbox",
      title: gettext("This product is archived"),
      text: gettext("It is off the site. Orders keep their lines and the stock numbers stay.")
    }
  end

  def banner(%{status: status, photos: []}) when status in [:draft, :hidden] do
    %{
      kind: :photo,
      tone: :warn,
      icon: "photo",
      title: off(status),
      text: gettext("It needs one photo before it can go live.")
    }
  end

  def banner(%{status: status}) when status in [:draft, :hidden] do
    %{
      kind: :off,
      tone: :warn,
      icon: "eye",
      title: off(status),
      text: gettext("Buyers do not see it. Set it live when it is ready.")
    }
  end

  def banner(%{listed: %{units: units}} = product) when is_integer(units) do
    out = Enum.filter(product.variants, &(&1.active and &1.listed.state == :sold_out))

    case {out, Enum.count(product.variants, & &1.active)} do
      {[], _all} -> nil
      {out, all} when length(out) == all -> sold_out(gettext("Sold out"), whole(product))
      {out, _all} -> sold_out(some(out), gettext("Buyers can still order the other variants."))
    end
  end

  def banner(_live), do: nil

  defp off(:draft), do: gettext("This product is a draft")
  defp off(:hidden), do: gettext("This product is hidden")

  defp sold_out(title, text),
    do: %{kind: :sold_out, tone: :bad, icon: "warn", title: title, text: text}

  defp some(out) do
    names = out |> Enum.take(3) |> Enum.map_join(", ", &VariantRow.label/1)
    more = length(out) - 3

    if more > 0,
      do:
        gettext("{$count} variants are sold out: {$names} and {$more} more",
          count: length(out),
          names: names,
          more: more
        ),
      else:
        gettext(
          ".input {$count :number}\n.match $count\none {{{$count} variant is sold out: {$names}}}\n* {{{$count} variants are sold out: {$names}}}",
          count: length(out),
          names: names
        )
  end

  defp whole(%{sold_out_way: :stop}), do: gettext("Buyers cannot order it until units come in.")
  defp whole(%{sold_out_way: :pre_order}), do: gettext("Buyers can still order it ahead.")

  defp whole(%{sold_out_way: :tell_me}),
    do: gettext("Buyers can ask to be told when it is back.")

  @doc "The options with their values, under the title of the variants."
  @spec options(map()) :: String.t()
  def options(%{options: []}), do: gettext("One variant, no options.")

  def options(%{options: options}),
    do: options |> Enum.map(&"#{&1.name}: #{Enum.join(&1.values, ", ")}") |> Bidi.dotted()

  @doc "The sums under the variants."
  @spec sums(map()) :: String.t()
  def sums(%{listed: %{units: nil}, variants: variants}) do
    gettext("{$variants}, always for sale.",
      variants: ProductRow.variants_words(length(variants))
    )
  end

  def sums(%{listed: %{units: units, currency: currency}, variants: variants} = product) do
    held = Enum.sum_by(variants, & &1.listed.held)

    first =
      gettext("{$variants}, {$units}, {$held} held by open orders.",
        variants: ProductRow.variants_words(length(variants)),
        units: ProductRow.to_sell(units),
        held: Localized.number(held)
      )

    case worth(product) do
      nothing when nothing in [nil, 0] ->
        first

      minor ->
        amount = minor |> Stores.money(currency) |> Money.words()
        first <> " " <> gettext("Stock worth {$amount} at cost.", amount: amount)
    end
  end

  # Of the units on the shelf, and only when the reader sees every cost.
  defp worth(%{is_set: true}), do: nil

  defp worth(%{variants: variants}) do
    costs = Enum.map(variants, &{Gate.open(&1).cost_minor, &1.listed.on_shelf})

    if Enum.all?(costs, fn {cost, _units} -> is_integer(cost) end),
      do: Enum.sum_by(costs, fn {cost, units} -> cost * units end)
  end

  @doc "What a buyer can do when it is sold out."
  @spec sold_out_way(map()) :: String.t() | nil
  def sold_out_way(%{count_stock: false}), do: nil
  def sold_out_way(%{sold_out_way: :stop}), do: gettext("Stops selling when sold out.")
  def sold_out_way(%{sold_out_way: :pre_order}), do: gettext("Sold ahead when sold out.")

  def sold_out_way(%{sold_out_way: :tell_me}),
    do: gettext("Buyers can ask to be told when it is back.")

  @doc "What a set can sell, what holds it back and how it is priced."
  @spec set(map()) :: String.t()
  def set(%{parts: parts} = product) do
    [can_sell(product), holds_back(parts), priced(product)]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" ")
  end

  defp can_sell(%{listed: %{units: nil}}), do: nil

  defp can_sell(%{listed: %{units: units}}),
    do: gettext("It can sell {$count} now: what its parts allow.", count: Localized.number(units))

  defp holds_back(parts) do
    case Enum.filter(parts, & &1.makes) do
      [_first, _second | _more] = counted ->
        %{part_variant: tight} = Enum.min_by(counted, & &1.makes)
        gettext("{$name} holds it back.", name: part_name(tight))

      _one ->
        nil
    end
  end

  defp priced(%{parts: parts, listed: %{currency: currency}} = product) do
    if Enum.all?(parts, & &1.part_variant.price_minor) do
      sum =
        parts
        |> Enum.sum_by(&(&1.quantity * &1.part_variant.price_minor))
        |> Stores.money(currency)
        |> Money.words()

      priced(product, sum)
    end
  end

  defp priced(%{set_price_way: :parts, set_percent_off: 0}, sum),
    do: gettext("Its price is the sum of the parts, {$sum}.", sum: sum)

  defp priced(%{set_price_way: :parts, set_percent_off: percent}, sum),
    do:
      gettext("Its price is the sum of the parts, {$sum}, minus {$percent}%.",
        sum: sum,
        percent: percent
      )

  defp priced(_own, sum),
    do: gettext("Its price is its own; the parts alone cost {$sum}.", sum: sum)

  @doc "What a part of a set is called: its product, and the variant when it has options."
  @spec part_name(map()) :: String.t()
  def part_name(%{listed: %{label: nil}} = variant), do: VariantRow.product(variant)

  def part_name(%{listed: %{label: label}} = variant),
    do: "#{VariantRow.product(variant)}, #{label}"

  @doc "The parcel's weight: one, or the lightest and the heaviest of the variants."
  @spec weights(map()) :: String.t()
  def weights(%{variants: variants}) do
    unit = Enum.find_value(variants, & &1.listed.weight_unit)

    case for(%{weight_grams: grams} <- variants, is_integer(grams), do: grams) do
      [] ->
        gettext("not set")

      grams ->
        {low, high} = Enum.min_max(grams)

        if low == high,
          do: Margin.weight(low, unit),
          else:
            gettext("{$from} to {$to}",
              from: Margin.weight(low, unit),
              to: Margin.weight(high, unit)
            )
    end
  end

  @doc """
  The languages of its store, the main one first: `%{code:, name:, main?:, state:, note:, can:}`, `can` what a press does
  (`:live`, `:draft`), nothing for the main one, and `:translate` for one with no text.
  """
  @spec languages(map()) :: [map()]
  def languages(%{site_id: site_id, texts: texts, language_states: states} = product) do
    [main | others] = Languages.site(site_id)
    words = Map.new(texts, &{&1.language, &1})

    [
      %{
        code: main,
        name: Languages.name(main),
        main?: true,
        state: product.status,
        note: main_note(words[main]),
        can: nil
      }
      | Enum.map(others, &language(&1, states[&1], words[&1], words[main]))
    ]
  end

  defp main_note(%{name: name}) when is_binary(name) and name != "",
    do: gettext("Main language, complete")

  defp main_note(_no_name), do: gettext("Main language, no name yet")

  defp language(code, state, text, main) do
    %{
      code: code,
      name: Languages.name(code),
      main?: false,
      state: if(can(state) == :translate, do: :untranslated, else: state),
      note: note(text, main),
      can: can(state)
    }
  end

  defp can(:live), do: :draft
  defp can(:draft), do: :live
  defp can(_no_text), do: :translate

  defp note(nil, _main), do: gettext("No text yet")
  defp note(%{name: name}, _main) when name in [nil, ""], do: gettext("No name yet")

  defp note(%{description: description}, %{description: main})
       when description in [nil, ""] and main not in [nil, ""],
       do: gettext("No description yet")

  defp note(_text, _main), do: gettext("Complete")

  @doc "What a buyer sees in a language that is not live."
  @spec languages_note(map()) :: String.t()
  def languages_note(%{status: :live, site_id: site_id}) do
    [main | _others] = Languages.site(site_id)

    gettext("A buyer whose language is not live sees the product in {$language}.",
      language: Languages.name(main)
    )
  end

  def languages_note(_not_live),
    do: gettext("The product is not live, so no language shows on the site now.")

  @doc "How it is taxed."
  @spec tax(map()) :: String.t()
  def tax(%{tax_kind: "none"}), do: gettext("Not taxed")
  def tax(%{tax_kind: "standard"}), do: gettext("Taxed by the rules of the store")
  def tax(%{tax_kind: kind}), do: gettext("Taxed as {$kind}", kind: kind)

  ## What happened

  @doc "An entry of `MishkaCommerce.Catalogue.Helpers.History` as the timeline draws it."
  @spec happened(map()) :: map()
  def happened(%{of: :product, what: what, data: data, by: by, at: at}) do
    {title, icon, tone} = changed(what, data)
    note = DoneBy.by(by || :system)
    %{title: title, icon: icon, tone: tone, note: note, at: Localized.ago(at)}
  end

  def happened(%{of: :stock, what: kind, data: data, at: at}) do
    note = Bidi.dotted([data.variant, data.place, data.note])

    %{
      title: moved(kind, abs(data.units)),
      icon: if(data.units < 0, do: "upload", else: "download"),
      tone: if(data.units < 0, do: :warn, else: :ok),
      note: note,
      at: Localized.ago(at)
    }
  end

  defp changed(what, _data) when what in [:create, :master_create],
    do: {gettext("Product made"), "plus", :mute}

  defp changed(:duplicate, _data), do: {gettext("Made as a copy"), "copy", :mute}
  defp changed(:publish, _data), do: {gettext("Set live"), "eye", :ok}
  defp changed(:unpublish, _data), do: {gettext("Set as a draft"), "edit", :warn}
  defp changed(:hide, _data), do: {gettext("Hidden from the site"), "lock", :warn}
  defp changed(:archive, _data), do: {gettext("Archived"), "inbox", :mute}
  defp changed(:restore, _data), do: {gettext("Brought back as a draft"), "undo", :info}

  defp changed(:set_language, %{"language" => language, "state" => "live"}),
    do: {gettext("Live in {$language}", language: Languages.name(language)), "globe", :ok}

  defp changed(:set_language, %{"language" => language}),
    do: {gettext("Not live in {$language}", language: Languages.name(language)), "globe", :warn}

  defp changed(_edit, _data), do: {gettext("Changed in the editor"), "edit", :info}

  defp moved(:start, count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} unit counted at the start}}\n* {{{$count} units counted at the start}}",
      count: count
    )
  end

  defp moved(:received, count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} unit received}}\n* {{{$count} units received}}",
      count: count
    )
  end

  defp moved(:counted, count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{Shelf counted, {$count} unit different}}\n* {{Shelf counted, {$count} units different}}",
      count: count
    )
  end

  defp moved(:damaged, count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} unit damaged or lost}}\n* {{{$count} units damaged or lost}}",
      count: count
    )
  end

  defp moved(:gift, count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} unit given away}}\n* {{{$count} units given away}}",
      count: count
    )
  end

  defp moved(:correction, count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{Corrected by {$count} unit}}\n* {{Corrected by {$count} units}}",
      count: count
    )
  end

  defp moved(:sold, count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} unit sent to a buyer}}\n* {{{$count} units sent to a buyer}}",
      count: count
    )
  end

  defp moved(:returned, count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} unit came back}}\n* {{{$count} units came back}}",
      count: count
    )
  end

  defp moved(_place, count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} unit moved between places}}\n* {{{$count} units moved between places}}",
      count: count
    )
  end
end
