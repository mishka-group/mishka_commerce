# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Offer do
  @moduledoc """
  What the page of an order offers its buyer to send back, and what became of what they sent back already, as the block
  `commerce-order-return` of the kit draws it. Only words and what a press needs are in it: no price, no name, no address.

  Nothing is offered after the days of the store (`MishkaCommerce.Returns.Rules`), nor for a line that went back already.
  `asked/2` reads what the form sent, and `MishkaCommerce.Returns.ask/2` checks all of it again.
  """

  use GuardedStruct

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Mail.Words
  alias MishkaCommerce.Returns.{Delivered, Reasons, Rules, Ways}

  @wants %{
    money: "My money back",
    another: "Another one",
    credit: "Store credit for a next order"
  }
  @settled %{
    money: "The money is on its way back to you.",
    another: "Another one is sent to you.",
    credit: "You have store credit for it. Use it at your next order."
  }
  @waits "The shop looks at it and writes to you."
  @there "The shop has it. You hear from us soon."
  @declined "The shop does not take it back."
  @pieces "%{quantity} × %{name}"
  @most_units 99

  guardedstruct do
    sub_field :pieces, list(struct()), structs: true, default: [] do
      field :id, String.t(), enforce: true
      field :name, String.t(), enforce: true
      field :note, String.t()

      field :units, list(tuple()),
        enforce: true,
        doc: "How many of it, as pairs of the words and the value."
    end

    field :reasons, list(tuple()), default: []
    field :wants, list(tuple()), default: []
    field :ways, list(tuple()), default: []

    sub_field :past, list(struct()), structs: true, default: [] do
      field :pieces, list(String.t()), default: []
      field :told, String.t(), enforce: true
      field :why, String.t(), doc: "What the store wrote with a no."
      field :label, String.t(), doc: "The address of the label to print."
    end
  end

  @doc "Every key this says, for `c:MishkaCommerce.Area.words/0`, with those of the reasons and the ways Commerce brings."
  @spec words() :: [String.t()]
  def words do
    kinds = Enum.map(Reasons.every(nil), &(&1.buyer_text || &1.label))
    ways = Enum.flat_map(Ways.all(), &[&1.label, &1.buyer_text])

    Enum.uniq(
      [@waits, @there, @declined, @pieces] ++
        Map.values(@wants) ++ Map.values(@settled) ++ kinds ++ Enum.reject(ways, &is_nil/1)
    )
  end

  @doc "What the order has to send back in the language that is spoken, or nil when there is nothing to say."
  @spec of(struct()) :: t() | nil
  def of(%{site_id: site_id} = order) do
    %{pieces: pieces, at: at} = Delivered.of(order)
    past = for one <- Delivered.returns(order), do: past(one)

    pieces =
      if in_time?(at, Rules.days(site_id)), do: Enum.filter(pieces, &(&1.left > 0)), else: []

    if past != [] or pieces != [],
      do: built(Map.merge(%{past: past}, if(pieces != [], do: open(pieces, site_id), else: %{})))
  end

  defp in_time?(_at, 0), do: false
  defp in_time?(nil, _days), do: true
  defp in_time?(at, days), do: DateTime.diff(DateTime.utc_now(), at, :day) <= days

  defp open(pieces, site_id) do
    %{
      pieces: Enum.map(pieces, &piece/1),
      reasons:
        for(one <- Reasons.all(site_id), do: {Words.said(one.buyer_text || one.label), one.key}),
      wants: for(one <- Rules.wants(site_id), do: {Words.said(@wants[one]), to_string(one)}),
      ways: for(one <- Ways.offered(site_id), do: {Words.said(one.label), one.key})
    }
  end

  defp piece(%{line: line, left: left}) do
    filled(%{
      id: line.id,
      name: line.name,
      note: line.variant_name,
      units:
        for(units <- 1..min(left, @most_units), do: {Localized.number(units), to_string(units)})
    })
  end

  defp past(%{lines: lines, state: state} = return) do
    filled(%{
      pieces:
        for(
          line <- lines,
          do: Words.said(@pieces, quantity: Localized.number(line.quantity), name: line.name)
        ),
      told: told(return),
      why: if(state == :declined, do: return.decline_reason),
      label: if(state == :approved, do: return.label_url)
    })
  end

  defp told(%{state: :asked}), do: Words.said(@waits)
  defp told(%{state: :declined}), do: Words.said(@declined)
  defp told(%{state: :settled, wants: wants}), do: Words.said(@settled[wants])

  defp told(%{state: :approved, way_back: key}) do
    case Ways.find(key) do
      %{buyer_text: "" <> text} -> Words.said(text)
      _nothing_to_say -> Words.said(@there)
    end
  end

  defp told(_on_its_way_to_the_money), do: Words.said(@there)

  @doc "An order that arrived, for the preview of the page."
  @spec sample([map()], String.t()) :: t()
  def sample(lines, site_id) do
    pieces =
      for {line, place} <- Enum.with_index(lines) do
        one = Localized.number(1)
        filled(%{id: "line-#{place}", name: line.name, note: line[:note], units: [{one, "1"}]})
      end

    built(%{open([], site_id) | pieces: pieces})
  end

  @doc """
  What the form of the block sent, as `MishkaCommerce.Returns.ask/2` takes it: `:error` for anything it could not have sent.
  """
  @spec asked(map()) :: {:ok, map()} | :error
  def asked(%{"pieces" => %{} = pieces, "reason" => "" <> reason} = params) do
    pieces =
      for {"" <> id, "" <> units} <- pieces,
          {units, ""} when units > 0 <- [Integer.parse(units)] do
        %{line_id: id, quantity: units}
      end

    given = params |> chosen() |> Map.merge(%{pieces: pieces, reason: reason})
    if pieces == [] or reason == "", do: :error, else: {:ok, given}
  end

  def asked(_nothing_chosen), do: :error

  defp chosen(params) do
    for {name, "" <> value} when value != "" <- [
          wants: params["wants"],
          way_back: params["way"],
          words: params["words"]
        ],
        into: %{},
        do: {name, value}
  end

  defp filled(map), do: Map.reject(map, fn {_name, value} -> value in [nil, ""] end)

  defp built(facts) do
    {:ok, offer} = builder(facts)
    offer
  end
end
