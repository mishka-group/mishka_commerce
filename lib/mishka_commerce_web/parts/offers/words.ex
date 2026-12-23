# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Offers.Words do
  @moduledoc """
  A discount in plain words: its rules on one line, when it runs, and, before it is saved, what it will do with
  a cart as an example. The example is counted by `MishkaCommerce.Offers.Apply`, as the checkout counts.

  A box of the kind's own that was left empty says nothing yet.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Buyers.Segments
  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.{Money, Offers}
  alias MishkaCommerce.Offers.{Apply, Cart, Kinds, Offer, Offered}
  alias MishkaCommerceWeb.Parts.Offers.Fields

  @thing 2_000
  @delivery 700

  ## A saved discount

  @doc "The rules beside what it gives: \"from $40.00 · first order only · once for each buyer · 500 uses in all\"."
  @spec rules(map()) :: String.t()
  def rules(discount) do
    [
      discount.cart_from_minor > 0 &&
        gettext("from {$amount}", amount: money(discount.cart_from_minor, discount.currency)),
      discount.first_order_only && gettext("first order only"),
      discount.once_per_customer && gettext("once for each buyer"),
      discount.limit_total && uses(discount.limit_total)
    ]
    |> Enum.filter(&is_binary/1)
    |> Enum.join(" · ")
  end

  defp uses(limit) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} use in all}}
      *   {{{$count} uses in all}}\
      """,
      count: limit
    )
  end

  @doc "The code, or that it has none."
  @spec code(map()) :: String.t()
  def code(%{code: code}) when is_binary(code), do: code
  def code(_automatic), do: gettext("Automatic, no code")

  @doc "The code, or the name of one that has none, for a sentence about it."
  @spec called(map()) :: String.t()
  def called(%{code: code}) when is_binary(code), do: code
  def called(%{name: name}), do: name

  @doc """
  Why a discount gives nothing, nil while something it is for is there: "Gives nothing: the collection it was for is
  deleted". It needs `for_nothing` and `for_nobody`.
  """
  @spec gone(map()) :: String.t() | nil
  def gone(%{for_nothing: true, product_ids: [], collection_ids: collections}) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{Gives nothing: the collection it was for is deleted}}
      *   {{Gives nothing: the collections it was for are deleted}}\
      """,
      count: length(collections)
    )
  end

  def gone(%{for_nothing: true, product_ids: products, collection_ids: []}) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{Gives nothing: the product it was for is deleted}}
      *   {{Gives nothing: the products it was for are deleted}}\
      """,
      count: length(products)
    )
  end

  def gone(%{for_nothing: true}), do: gettext("Gives nothing: all it was for is deleted")
  def gone(%{for_nobody: true}), do: gettext("Gives nothing: the segment it was for is deleted")
  def gone(_something_is_there), do: nil

  @doc """
  What deleting this product or this collection does to the discounts that are only for it, to end the question before
  it: " One discount is only for it, and gives nothing after that." Empty when there is none.
  """
  @spec only_for(struct()) :: String.t()
  def only_for(thing) do
    case Offers.only_for(thing) do
      0 -> ""
      count -> " " <> only_for_it(count)
    end
  end

  defp only_for_it(count) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} discount is only for it, and gives nothing after that.}}
      *   {{{$count} discounts are only for it, and give nothing after that.}}\
      """,
      count: count
    )
  end

  @doc "When it runs."
  @spec runs(map()) :: String.t()
  def runs(%{state: :draft}), do: gettext("not started")

  def runs(%{state: :scheduled, starts_on: day, ends_on: %Date{} = last}),
    do:
      gettext("starts {$day}, ends {$last}", day: Localized.date(day), last: Localized.date(last))

  def runs(%{state: :scheduled, starts_on: day}),
    do: gettext("starts {$day}", day: Localized.date(day))

  def runs(%{state: state, ends_on: %Date{} = day}) when state in [:ended, :used_up],
    do: gettext("until {$day}", day: Localized.date(day))

  def runs(%{ends_on: %Date{} = day}), do: gettext("ends {$day}", day: Localized.date(day))

  def runs(%{starts_on: %Date{} = day}),
    do: gettext("since {$day}, no end", day: Localized.date(day))

  def runs(_discount), do: gettext("no end")

  ## Before it is saved

  @doc "Whether enough is filled in to say what the discount will do."
  @spec ready?(map()) :: boolean()
  def ready?(state), do: is_binary(FormStore.currency(state)) and match?({:ok, _}, offer(state))

  @doc "What the discount will do, with an example."
  @spec does(map()) :: String.t()
  def does(state) do
    currency = FormStore.currency(state)

    case offer(state) do
      {:ok, offer} ->
        if Fields.for_what_is_gone?(state),
          do:
            gettext(
              "What it was for is deleted, so no cart gets it until you pick something else."
            ),
          else: promise(state, offer, currency)

      :not_yet ->
        ""
    end
  end

  defp promise(state, offer, currency) do
    [
      how(state),
      first_order(state),
      example(offer, currency),
      beginning(state),
      limits(state)
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" ")
  end

  defp offer(state) do
    kind = Fields.value(state, :kind)

    facts =
      Map.new([:percent, :amount_minor, :buy_count, :get_count], &{&1, Fields.value(state, &1)})

    if filled?(kind, facts) and not Fields.refused?(state, :percent) do
      {:ok, offer} =
        facts
        |> Map.reject(&match?({_key, nil}, &1))
        |> Map.merge(%{id: "new", name: "new", kind: kind, automatic: true})
        |> Offer.builder()

      with_plugin(offer, kind, state)
    else
      :not_yet
    end
  end

  defp filled?("percent", %{percent: percent}), do: is_integer(percent) and percent in 1..100
  defp filled?("amount", %{amount_minor: minor}), do: is_integer(minor) and minor > 0

  defp filled?("buy_x_get_y", %{buy_count: buy, get_count: get, percent: percent}),
    do:
      is_integer(buy) and is_integer(get) and buy > 0 and get > 0 and
        (is_nil(percent) or percent in 1..100)

  defp filled?(kind, _facts), do: is_binary(kind)

  defp with_plugin(offer, kind, state) do
    site_id = FormStore.store(state)

    with true <- kind not in Kinds.built_in() and is_binary(site_id),
         {:ok, plugin} <- Kinds.plugin(kind, site_id),
         {:ok, data} <- Kinds.cast(kind, Fields.value(state, :data) || %{}, site_id) do
      {:ok, %{offer | plugin: plugin, data: data}}
    else
      false -> {:ok, offer}
      _off_or_not_filled -> :not_yet
    end
    |> from(Fields.value(state, :cart_from_minor))
  end

  defp from({:ok, offer}, minor) when is_integer(minor),
    do: {:ok, %{offer | cart_from_minor: minor}}

  defp from(found, _none), do: found

  defp how(state), do: state |> way() |> got_by(segment(state))

  defp way(state) do
    code = Fields.value(state, code_field(state))

    cond do
      not Fields.by_code?(state) -> :by_itself
      is_binary(code) and code != "" -> {:typed, String.upcase(String.trim(code))}
      state.mode == :update -> :its_code
      true -> :made
    end
  end

  defp segment(state) do
    case Fields.value(state, :segment_id) do
      id when is_binary(id) ->
        state
        |> FormStore.store()
        |> Segments.names()
        |> Enum.find_value(:gone, fn {name, one} -> one == id && {:in, name} end)

      _none ->
        :everybody
    end
  end

  defp got_by(_way, :gone), do: gettext("Its segment is gone, so nobody can use it.")

  defp got_by(:by_itself, :everybody), do: gettext("Every cart that fits gets it by itself.")

  defp got_by(:by_itself, {:in, name}),
    do: gettext("Every cart of a buyer in {$segment} that fits gets it by itself.", segment: name)

  defp got_by({:typed, code}, :everybody),
    do: gettext("The buyer types {$code} at the checkout.", code: code)

  defp got_by({:typed, code}, {:in, name}),
    do: gettext("A buyer in {$segment} types {$code} at the checkout.", segment: name, code: code)

  defp got_by(:its_code, :everybody), do: gettext("The buyer types its code at the checkout.")

  defp got_by(:its_code, {:in, name}),
    do: gettext("A buyer in {$segment} types its code at the checkout.", segment: name)

  defp got_by(:made, :everybody),
    do: gettext("We make a code nobody can guess, and the buyer types it at the checkout.")

  defp got_by(:made, {:in, name}),
    do:
      gettext(
        "We make a code nobody can guess, and a buyer in {$segment} types it at the checkout.",
        segment: name
      )

  defp first_order(state) do
    if Fields.value(state, :first_order_only), do: gettext("It counts only on a first order.")
  end

  defp code_field(%{mode: :update}), do: :new_code
  defp code_field(_new), do: :code

  defp example(%{kind: "free_delivery"} = offer, currency) do
    gettext("Example: a parcel of {$delivery} is sent for free{$from}.",
      delivery: money(@delivery, currency),
      from: from_words(offer, currency)
    )
  end

  defp example(%{kind: "buy_x_get_y", buy_count: buy, get_count: get} = offer, currency) do
    applied = counted(offer, @thing, buy + get, currency)

    gettext(
      "Example: buy {$buy} at {$price} each and get {$get} more {$cheaper}. All {$count} cost {$after} instead of {$before}.",
      buy: buy,
      get: get,
      count: buy + get,
      cheaper: cheaper(offer.percent || 100),
      price: money(@thing, currency),
      before: money(applied.items_minor, currency),
      after: money(applied.total_minor, currency)
    )
  end

  defp example(offer, currency) do
    price = Enum.max([2 * @thing, offer.cart_from_minor, 2 * (offer.amount_minor || 0)])
    applied = counted(offer, price, 1, currency)

    gettext("Example: a cart of {$before} costs {$after}{$from}.",
      before: money(applied.items_minor, currency),
      after: money(applied.total_minor, currency),
      from: from_words(offer, currency)
    )
  end

  defp cheaper(100), do: gettext("for free")

  defp cheaper(percent),
    do: gettext("at {$percent} off", percent: Localized.number(percent / 100, format: :percent))

  defp from_words(%{cart_from_minor: from}, currency) when from > 0,
    do: gettext(", and a cart below {$amount} gets nothing", amount: money(from, currency))

  defp from_words(_offer, _currency), do: ""

  defp counted(offer, price, quantity, currency) do
    {:ok, cart} =
      Cart.builder(%{
        currency: currency,
        lines: [%{id: "thing", unit_minor: price, quantity: quantity}],
        delivery_minor: 0
      })

    {:ok, offered} = Offered.builder(%{})
    Apply.apply(cart, %{offered | automatic: [%{offer | cart_from_minor: 0}]})
  end

  defp beginning(%{mode: :create} = state) do
    case {Fields.value(state, :start), Fields.value(state, :starts_on)} do
      {:draft, _day} -> gettext("It is kept as a draft: nobody can use it yet.")
      {:later, %Date{} = day} -> gettext("It starts on {$day}.", day: Localized.date(day))
      {:later, _no_day} -> nil
      _now -> gettext("It works from the moment you create it.")
    end
  end

  defp beginning(_state), do: gettext("The next cart gets the new rules.")

  defp limits(state) do
    case {Fields.value(state, :ends_on), Fields.value(state, :limit_total)} do
      {%Date{} = day, limit} when is_integer(limit) and limit > 0 ->
        gettext(
          ".input {$count :number}\n.match $count\none {{It ends after {$day}, or once it was used {$count} time.}}\n* {{It ends after {$day}, or once it was used {$count} times.}}",
          day: Localized.date(day),
          count: limit
        )

      {%Date{} = day, _none} ->
        gettext("It ends after {$day}.", day: Localized.date(day))

      {_no_end, limit} when is_integer(limit) and limit > 0 ->
        gettext(
          ".input {$count :number}\n.match $count\none {{It ends once it was used {$count} time.}}\n* {{It ends once it was used {$count} times.}}",
          count: limit
        )

      _neither ->
        nil
    end
  end

  @doc "An amount in the smallest unit, as people read it."
  @spec money(integer(), String.t()) :: String.t()
  def money(minor, currency) do
    {:ok, money} = Money.new(minor, currency)
    Money.format(money)
  end
end
