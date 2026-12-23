# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.VariantCells do
  @moduledoc """
  The cells of the price grid (`MishkaCommerceWeb.Templates.EditGrid`): what may be typed into each, and how the changes are
  saved.

  A price is not typed over on a set that follows its parts. The number on the shelf is for who holds the stock's permission,
  for a counted product that is no set, in a store with one place. The status is of the product, so it stands on its first
  variant.

  `check/2` says what is wrong with a row as soon as a cell is left, and stops a save. `save/2` saves the prices of a row together (`MishkaCommerce.Catalogue.reprice/2`), the shelf numbers of a store all or none
  (`MishkaCommerce.Stock.count/2`) and the statuses one by one, each in the store of its row. What was refused stays in its
  cell with the words of why, and the rest is kept.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Localized
  alias MishkaCommerce.{Amount, Catalogue, Stock}
  alias MishkaCommerce.Catalogue.Validations.CompareAt
  alias MishkaCommerceWeb.Parts.Catalogue.{Moves, ProductRow}
  alias MishkaCommerceWeb.Shared.Refusal

  @stock ["admin:dashboard:commerce:stock"]
  @moves %{"live" => :publish, "draft" => :unpublish, "hidden" => :hide}
  @most_units 99_999

  ## What may be typed

  @doc "The cell of the price."
  @spec price(map(), map()) :: map() | nil
  def price(%{listed: %{follows_parts?: true}}, _state), do: nil
  def price(%{listed: listed}, _state), do: money(listed.price, nil)

  @doc "The cell of the price before."
  @spec before(map(), map()) :: map() | nil
  def before(%{listed: %{follows_parts?: true}}, _state), do: nil
  def before(%{listed: listed}, _state), do: money(listed.before, gettext("None"))

  defp money(nil, hint), do: %{type: :text, value: "", placeholder: hint}
  defp money(price, _hint), do: %{type: :text, value: Amount.typed(price)}

  @doc "The cell of the number on the shelf."
  @spec shelf(map(), map()) :: map() | nil
  def shelf(%{listed: %{counted?: true, set?: false, places?: false} = listed}, %{
        current_user: user
      }) do
    if stock?(user),
      do: %{type: :number, min: 0, step: 1, value: to_string(listed.on_shelf), note: held(listed)}
  end

  def shelf(_not_typed, _state), do: nil

  defp stock?(user), do: AccessPermissions.match?(user, %{}, permissions: @stock)

  defp held(%{held: 0}), do: nil
  defp held(%{held: units}), do: gettext("{$count} held", count: units)

  @doc "The cell of the status of its product."
  @spec status(map(), map()) :: map() | nil
  def status(%{position: 0, listed: %{status: status}}, _state) when status != :archived do
    %{
      type: :select,
      value: to_string(status),
      options: [
        {gettext("Live"), "live"},
        {gettext("Draft"), "draft"},
        {gettext("Hidden"), "hidden"}
      ]
    }
  end

  def status(_another, _state), do: nil

  ## What is wrong with it

  @doc "The cells of one row that cannot be saved as they are typed, with the words of why."
  @spec check(map(), map()) :: %{String.t() => String.t()}
  def check(edit, _state) do
    {_price, wrong} = typed_price(edit)
    Map.merge(wrong, checked_shelf(edit))
  end

  defp checked_shelf(%{changes: %{"shelf" => typed}, record: %{listed: listed}}) do
    held = listed[:held] || 0

    case units(typed) do
      nil -> %{"shelf" => whole_number()}
      units when units < held -> %{"shelf" => under_held(held)}
      _right -> %{}
    end
  end

  defp checked_shelf(_not_counted), do: %{}

  defp units(typed) do
    case Integer.parse(String.trim(typed)) do
      {units, ""} when units in 0..@most_units//1 -> units
      _no_number -> nil
    end
  end

  defp whole_number,
    do: gettext("needs a whole number from 0 to {$most}", most: Localized.number(@most_units))

  defp under_held(held),
    do: gettext("cannot go under {$count}, held for buyers", count: held)

  ## Saving

  @doc "Saves what was typed, and gives back the cells that were not kept with the words of why."
  @spec save([map()], map()) :: %{String.t() => %{String.t() => String.t()}}
  def save(edits, %{current_user: user}) do
    edits
    |> Enum.group_by(& &1.record.site_id)
    |> Enum.flat_map(fn {site_id, edits} ->
      scope = [tenant: site_id, actor: user]
      prices(edits, scope) ++ shelves(edits, scope) ++ statuses(edits, scope)
    end)
    |> Enum.reduce(%{}, fn {id, column, words}, errors ->
      Map.update(errors, id, %{column => words}, &Map.put(&1, column, words))
    end)
  end

  defp prices(edits, scope) do
    {right, wrong} =
      edits
      |> Enum.filter(&(is_map_key(&1.changes, "price") or is_map_key(&1.changes, "before")))
      |> Enum.map(&typed_price/1)
      |> Enum.split_with(fn {_price, wrong} -> wrong == %{} end)

    refused =
      right
      |> Enum.map(fn {price, _none} -> price end)
      |> Enum.chunk_every(100)
      |> Enum.flat_map(&Catalogue.reprice(&1, scope).refused)
      |> Map.new(&{&1.id, &1.error})

    not_kept =
      for %{record: %{id: id}, changes: changes} <- edits,
          error = refused[id],
          column <- ["price", "before"],
          is_map_key(changes, column),
          do: {id, column, why(error)}

    unread = for {%{id: id}, wrong} <- wrong, {column, words} <- wrong, do: {id, column, words}
    unread ++ not_kept
  end

  # The prices of a row as they would be saved, and the cells of them that cannot be.
  defp typed_price(%{record: %{id: id, version: version, listed: listed}, changes: changes}) do
    price = amount(changes, "price", listed.price, listed.currency)
    before = amount(changes, "before", listed.before, listed.currency)

    wrong =
      for({:error, column, words} <- [price, before], into: %{}, do: {column, words})
      |> Map.merge(higher(before, price, changes))

    {%{id: id, version: version, price: kept(price), compare_at: kept(before)}, wrong}
  end

  defp kept({:ok, amount}), do: amount
  defp kept(_wrong), do: nil

  defp amount(changes, column, was, currency) do
    case changes do
      %{^column => ""} when column == "before" ->
        {:ok, nil}

      %{^column => typed} ->
        typed |> Amount.read(currency) |> above_zero() |> read(column, currency)

      _unchanged ->
        {:ok, was}
    end
  end

  defp above_zero({:ok, amount}),
    do: if(Money.positive?(amount), do: {:ok, amount}, else: {:error, :nothing})

  defp above_zero(unreadable), do: unreadable

  defp read({:ok, amount}, _column, _currency), do: {:ok, amount}

  defp read({:error, :too_many_decimals}, column, currency) do
    words =
      case Amount.places(currency) do
        0 ->
          gettext("needs a whole price, because {$currency} has no decimals", currency: currency)

        digits ->
          gettext(
            ".input {$count :number}\n.match $count\none {{has a price with more than {$count} decimal}}\n* {{has a price with more than {$count} decimals}}",
            count: digits
          )
      end

    {:error, column, words}
  end

  defp read({:error, :not_a_number}, "price", _currency),
    do: {:error, "price", gettext("needs a number, such as 12.50")}

  defp read({:error, :not_a_number}, column, _currency),
    do: {:error, column, gettext("needs a number, such as 12.50, or an empty cell")}

  defp read({:error, :too_large}, column, _currency),
    do: {:error, column, gettext("is larger than a price can be")}

  defp read(_zero_or_less, "price", _currency),
    do: {:error, "price", gettext("needs a price above 0")}

  defp read(_zero_or_less, column, _currency),
    do: {:error, column, gettext("needs a price above 0, or an empty cell")}

  defp higher({:ok, %Money{} = before}, {:ok, price}, changes) do
    column = if is_map_key(changes, "before"), do: "before", else: "price"

    if CompareAt.higher?(before, price),
      do: %{},
      else: %{
        column => gettext("needs a price before that is higher than its price, or an empty cell")
      }
  end

  defp higher(_before, _price, _changes), do: %{}

  defp shelves(edits, scope) do
    {right, wrong} =
      for(%{changes: %{"shelf" => typed}} = edit <- edits, do: counted(edit, typed))
      |> Enum.split_with(&is_integer(&1.units))

    Enum.map(wrong, &{&1.id, "shelf", whole_number()}) ++ count(right, scope)
  end

  defp counted(%{record: %{id: id}, seen: seen}, typed),
    do: %{id: id, units: units(typed), seen: units(seen["shelf"])}

  defp count([], _scope), do: []

  defp count(rows, scope) do
    case Stock.count(rows, scope) do
      {:ok, _group_id} ->
        []

      {:error, %{errors: errors} = refused} ->
        named = for %{path: [id | _rest]} <- errors, into: MapSet.new(), do: id
        Enum.map(rows, &{&1.id, "shelf", uncounted(&1.id, named, why(refused))})
    end
  end

  # A count is saved whole or not at all, so the numbers beside a wrong one are told so.
  defp uncounted(id, named, words) do
    if id in named or MapSet.size(named) == 0,
      do: words,
      else: gettext("not saved, because another number was refused")
  end

  defp statuses(edits, scope) do
    for {status, move} <- @moves,
        rows =
          for(%{changes: %{"status" => ^status}, record: record} <- edits, do: record),
        rows != [],
        %{id: product_id, error: error} <- moved(rows, move, scope),
        %{id: id, product_id: ^product_id} <- rows do
      {id, "status", Moves.why(move, error)}
    end
  end

  defp moved(rows, move, scope) do
    rows
    |> Enum.map(& &1.product_id)
    |> Enum.chunk_every(Moves.most())
    |> Enum.flat_map(&Catalogue.each_product(&1, move, scope).refused)
  end

  defp why(%Ash.Error.Invalid{errors: errors} = error) do
    if Enum.any?(errors, &is_struct(&1, Ash.Error.Changes.StaleRecord)),
      do: gettext("changed by somebody else since you opened the grid"),
      else: Refusal.sentence(error)
  end

  defp why(error), do: Refusal.sentence(error)

  @doc "How many variants were saved, in words."
  @spec saved(non_neg_integer()) :: String.t()
  def saved(count), do: gettext("Saved: {$what}.", what: ProductRow.variants_words(count))
end
