# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Buyers.MergeWords do
  @moduledoc """
  What the merge form says (`MishkaCommerce.Buyers.MergeForm`), from the two people the page handed it.

  What another part of the shop or a plugin moves brings its own words.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Helpers.Bidi

  @doc "The form's `on_validate`: tells the page who was picked. What was sent stays as it is."
  @spec picked(map(), map()) :: map()
  def picked(%{"_target" => ["form", "other_id"], "form" => %{"other_id" => id}} = params, _state)
      when is_binary(id) do
    send(self(), {:buyers_merge_with, id})
    params
  end

  def picked(params, _state), do: params

  @doc "Whether the page left the second customer to be picked."
  @spec asks?(map()) :: boolean()
  def asks?(%{defaults: %{ask: true}}), do: true
  def asks?(_state), do: false

  @doc "Whether both customers are known by now."
  @spec known?(map()) :: boolean()
  def known?(%{defaults: %{one: %{}, other: %{}}}), do: true
  def known?(_state), do: false

  @doc "The customers of the store to pick the second one from."
  @spec others(Ash.Query.t(), map()) :: Ash.Query.t()
  def others(query, %{defaults: %{one_id: one_id}}) do
    query
    |> Ash.Query.filter(id != ^one_id and not is_erased)
    |> Ash.Query.load([:has_account])
    |> Ash.Query.sort(:by_name)
  end

  def others(query, _state), do: Ash.Query.filter(query, false)

  @doc "How a customer reads in the picker."
  @spec other_label(map()) :: String.t()
  def other_label(%{name: name, email: email}),
    do: Bidi.dotted([name, email]) || ""

  @doc "The label of the picker."
  @spec other_field() :: String.t()
  def other_field, do: dgettext("mishka_gervaz", "Merge with")

  @doc "The line on top."
  @spec usual(map()) :: String.t()
  def usual(_state) do
    gettext(
      "The usual case: the same person bought once as a guest and once with an account. After the merge it is one buyer with everything of both."
    )
  end

  @doc "The cards of who stays."
  @spec keep_options(map()) :: [map()]
  def keep_options(%{defaults: %{one: %{} = one} = defaults}) do
    case defaults[:other] do
      nil ->
        [card(one, :one), %{label: gettext("The one you pick above"), value: :other}]

      other ->
        [card(one, :one), card(other, :other)]
    end
  end

  def keep_options(_state), do: []

  defp card(person, value),
    do: %{
      label: person.name,
      value: value,
      description: Bidi.dotted([person.email, account(person)])
    }

  defp account(%{account?: true}), do: gettext("has an account")
  defp account(_guest), do: gettext("no account")

  @doc "The cards of the email that is kept."
  @spec email_options(map()) :: [map()]
  def email_options(state), do: of_both(state, :email)

  @doc "The cards of the name that is kept."
  @spec name_options(map()) :: [map()]
  def name_options(state), do: of_both(state, :name)

  defp of_both(state, field) do
    case two(state) do
      {stays, goes} ->
        [
          %{label: stays[field], value: :stays, description: gettext("Of the one that stays")},
          %{label: goes[field], value: :goes, description: gettext("Of the other one")}
        ]

      nil ->
        []
    end
  end

  defp two(%{defaults: %{one: %{} = one, other: %{} = other}} = state) do
    case AshPhoenix.Form.value(state.form.source, :keep) |> to_string() do
      "other" -> {other, one}
      _one -> {one, other}
    end
  end

  defp two(_state), do: nil

  @doc "Everything that moves to the one who stays, counted."
  @spec moves(map()) :: String.t()
  def moves(state) do
    case two(state) do
      {stays, goes} ->
        gettext("What moves from {$from} to {$to}: {$things}",
          from: goes.name,
          to: stays.name,
          things: goes.moves |> Enum.filter(&(&1.count > 0)) |> Enum.map(&move/1) |> said()
        )

      nil ->
        ""
    end
  end

  defp said([]),
    do: gettext("their answers about emails and what happened. There is nothing more.")

  defp said(moves) do
    gettext("{$things}, their answers about emails and what happened.",
      things: Localized.list(moves, list_style: :unit)
    )
  end

  defp move(%{key: :addresses, count: count}) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} address}}
      *   {{{$count} addresses}}\
      """,
      count: count
    )
  end

  defp move(%{key: :notes, count: count}) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} note}}
      *   {{{$count} notes}}\
      """,
      count: count
    )
  end

  defp move(%{key: :tags, count: count}) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} tag}}
      *   {{{$count} tags}}\
      """,
      count: count
    )
  end

  defp move(%{key: :credit, amount: %Money{} = amount}),
    do: gettext("{$amount} of store credit", amount: Amount.words(amount))

  defp move(%{key: :discounts, count: count}) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} use of a discount}}
      *   {{{$count} uses of discounts}}\
      """,
      count: count
    )
  end

  defp move(%{key: :orders, count: count}) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} order}}
      *   {{{$count} orders}}\
      """,
      count: count
    )
  end

  defp move(%{label: label}) when is_binary(label), do: label
end
