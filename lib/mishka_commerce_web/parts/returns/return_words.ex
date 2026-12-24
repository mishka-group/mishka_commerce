# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Returns.ReturnWords do
  @moduledoc "A return (`MishkaCommerce.Returns.Return`) in words for who answers it: its state, its steps, what the buyer gets and how it comes back."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Returns.{Reasons, Ways}
  alias MishkaCommerceWeb.Design
  alias MishkaCommerceWeb.Parts.Orders.OrderWords

  @doc "The page of a return."
  @spec path(map() | String.t()) :: String.t()
  def path(%{id: id}), do: path(id)
  def path(id), do: "/admin/dashboard/commerce/returns/" <> id

  @doc "The tabs of the list."
  @spec tabs() :: [{String.t(), String.t()}]
  def tabs do
    [
      {gettext("Needs an answer"), "asked"},
      {gettext("On the way back"), "on_way"},
      {gettext("Came back"), "came"},
      {gettext("Closed"), "closed"}
    ]
  end

  @doc "What the buyer can get, for a choice."
  @spec wishes() :: [{String.t(), String.t()}]
  def wishes, do: for(wants <- [:money, :another, :credit], do: {wants(wants), to_string(wants)})

  @doc "The reasons of the reader's store, for a choice. On All stores they are those Commerce brings."
  @spec reasons(map()) :: [{String.t(), String.t()}]
  def reasons(%{current_user: %{site_id: site_id}}),
    do: for(reason <- Reasons.every(site_id), do: {translated(reason.label), reason.key})

  @doc "What the buyer gets."
  @spec wants(atom()) :: String.t()
  def wants(:money), do: gettext("Money back")
  def wants(:another), do: gettext("Another one")
  def wants(:credit), do: gettext("Store credit")

  @doc "What a way back is called. One whose plugin is gone is its key."
  @spec way(String.t()) :: String.t()
  def way(key) do
    case Ways.find(key) do
      %{label: label} -> translated(label)
      nil -> key
    end
  end

  @doc "A text of a plugin, in the reader's language."
  @spec translated(String.t()) :: String.t()
  def translated(words), do: Gettext.dgettext(MishkaCmsCore.Gettext, "default", words)

  @doc "The pill of a return."
  @spec pill(struct()) :: Design.entry()
  def pill(%{state: :asked}), do: Design.entry(:return, :asked)
  def pill(%{state: :approved}), do: Design.entry(:return, :on_its_way_back)
  def pill(%{state: :declined}), do: Design.entry(:return, :declined)
  def pill(%{state: :settling, trouble: nil}), do: Design.pill(:info, gettext("Money on its way"))
  def pill(%{state: :settling}), do: Design.pill(:bad, gettext("The money is stuck"))
  def pill(%{state: :received}), do: Design.entry(:return, :received)
  def pill(%{state: :settled, wants: :another}), do: Design.entry(:return, :replaced)

  def pill(%{state: :settled, wants: :credit}),
    do: Design.pill(:ok, gettext("Store credit given"))

  def pill(%{state: :settled}), do: Design.entry(:return, :refunded)

  @doc "The first piece, and how many more."
  @spec called([struct()]) :: String.t()
  def called([]), do: gettext("Nothing")
  def called([line]), do: line.name

  def called([line | more]),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$piece} and {$count} more}}\n* {{{$piece} and {$count} more}}",
        piece: line.name,
        count: length(more)
      )

  @doc "The title of the page of a return."
  @spec title([struct()]) :: String.t()
  def title(lines), do: gettext("Return of {$pieces}", pieces: called(lines))

  @doc "What the buyer is called."
  @spec buyer(map()) :: String.t()
  def buyer(%{name: "" <> name}), do: name
  def buyer(_nobody), do: gettext("No name")

  @doc "The town of the buyer and its country."
  @spec town(map()) :: String.t() | nil
  def town(about) do
    case Enum.reject([about[:city], OrderWords.country(about[:country])], &(&1 in [nil, ""])) do
      [] -> nil
      said -> Enum.join(said, ", ")
    end
  end

  @doc "Whether it was asked for in time."
  @spec in_time(struct()) :: String.t()
  def in_time(%{day: nil}), do: gettext("Nobody knows when it arrived")

  def in_time(%{day: day, days: days}) when day > days,
    do:
      gettext(
        ".input {$day :number}\n.input {$days :number}\n.match $day\none {{No, {$day} day after the delivery. The rules give {$days}}}\n* {{No, {$day} days after the delivery. The rules give {$days}}}",
        day: day,
        days: days
      )

  def in_time(%{day: day, days: days}),
    do:
      gettext(
        ".input {$day :number}\n.input {$days :number}\n{{Yes, day {$day} of {$days} after the delivery}}",
        day: day,
        days: days
      )

  @doc "How far the return is, for `MishkaCommerceWeb.Components.steps_strip/1`."
  @spec steps(struct()) :: [map()]
  def steps(%{state: :declined} = return) do
    [
      done(gettext("Asked"), return.asked_at),
      done(gettext("Declined"), return.declined_at)
    ]
  end

  def steps(%{state: state} = return) do
    here = Enum.find_index([:asked, :approved, :received, :settling, :settled], &(&1 == state))

    way =
      if comes_back?(return),
        do: [{gettext("Came back"), return.received_at, 2}],
        else: []

    [
      {gettext("Asked"), return.asked_at, 0},
      {gettext("Approved"), return.approved_at, 1} | way ++ [{last(return), return.settled_at, 4}]
    ]
    |> Enum.map(fn {label, at, place} -> {label, at, place <= here} end)
    |> standing()
  end

  defp standing(stops) do
    now = Enum.find_index(stops, fn {_label, _at, reached?} -> not reached? end)

    for {{label, at, reached?}, place} <- Enum.with_index(stops) do
      cond do
        reached? -> done(label, at)
        place == now -> %{label: label, state: :now, note: gettext("waits for you")}
        true -> %{label: label, state: :next, note: gettext("not yet")}
      end
    end
  end

  defp done(label, at), do: %{label: label, state: :done, note: at && Localized.ago(at)}

  defp last(%{wants: :another}), do: gettext("Replaced")
  defp last(%{wants: :credit}), do: gettext("Store credit")
  defp last(_money), do: gettext("Refunded")

  @doc "Whether anything travels back."
  @spec comes_back?(struct()) :: boolean()
  def comes_back?(%{way_back: key}) do
    case Ways.find(key) do
      %{comes_back: comes_back?} -> comes_back?
      nil -> true
    end
  end

  @doc "What the buyer got in the end."
  @spec settled(struct()) :: String.t()
  def settled(%{wants: :another}),
    do: gettext("Another one is ordered for the buyer. Pack it like any other order.")

  def settled(%{wants: :credit, given: given}),
    do: gettext("{$amount} is on the account of the buyer.", amount: Amount.words(given))

  def settled(%{given: given}),
    do: gettext("{$amount} goes back to the buyer.", amount: Amount.words(given))

  @doc "How many returns."
  @spec returns(non_neg_integer()) :: String.t()
  def returns(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} return}}\n* {{{$count} returns}}",
      count: count
    )
  end

  @doc "A tip for the reason most things came back for, or nil."
  @spec tip([map()]) :: String.t() | nil
  def tip([%{key: "damaged", count: count} | _others]) when count > 1,
    do:
      gettext(
        "Most came back broken on the way. A stronger box costs less than a refund and a second parcel."
      )

  def tip([%{key: "not_as_described", count: count} | _others]) when count > 1,
    do: gettext("Most were not as described. Look at the photos and the text of those products.")

  def tip(_reasons), do: nil
end
