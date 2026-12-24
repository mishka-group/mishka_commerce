# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.FieldConditions do
  @moduledoc """
  The custom fields a store put on its filters, as conditions of a group that fills itself (`MishkaCommerce.Conditions`): a
  collection asks those of its products and their variants, a segment those of its customers, a rule those of an order.

      %{"field" => "custom.glaze", "op" => "is", "value" => "Oat"}

  | Kind | Asked as |
  |---|---|
  | text | contains, is |
  | number, amount | is under, is over |
  | yes or no | is yes, is no. A record nobody answered for is a no |
  | date | is in the last days, is more than days ago, is in the next days |
  | choice, record | is, is not. A record with none is not it |
  | link, file | is filled in |

  Each comes to a question over `field_values`, which has an index for it (`MishkaCommerce.Custom.FieldValue`). A field that was
  put away holds for nobody.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  import Ash.Expr

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.Helpers.Stores
  alias MishkaCommerce.Conditions.Condition
  alias MishkaCommerce.Custom.{Fields, Kinds}

  @prefix "custom."
  @number %{decimals: 2, min: 0, max: 9_999_999}
  @most_days 3_650

  @doc "Whether a condition looks at a custom field."
  @spec ours?(map()) :: boolean()
  def ours?(%{"field" => @prefix <> _name}), do: true
  def ours?(_condition), do: false

  @doc "The fields of `records` that can be asked in the store, as the rows of a form take them."
  @spec all([atom()], String.t() | nil) :: [map()]
  def all(_records, nil), do: []

  def all(records, site_id) do
    language = Gettext.get_locale(MishkaCmsCore.Gettext)

    for field <- Fields.all(site_id), field.record in records, :filter in field.places do
      input = Kinds.input(field, site_id, language)

      Map.merge(asked(field, input, site_id), %{
        key: field.key,
        label: field.name,
        icon: "sliders",
        note: gettext("A custom field of this store.")
      })
    end
  end

  @doc """
  The choices of those fields for a filter of a list, `{"Glaze: Oat", "custom.glaze=Oat"}`: of a choice, a record and a yes or no.
  """
  @spec picks([atom()], String.t() | nil) :: [{String.t(), String.t()}]
  def picks(records, site_id) do
    for %{kind: :choice, key: key, label: label, choices: choices} <- all(records, site_id),
        {choice, value} <- choices,
        do: {gettext("{$field}: {$choice}", field: label, choice: choice), key <> "=" <> value}
  end

  @doc "What a pick of `picks/2` asks, or nil for one that is none."
  @spec picked(String.t(), [atom()], String.t()) :: term() | nil
  def picked(pick, records, site_id) do
    case String.split(pick, "=", parts: 2) do
      [@prefix <> _name = key, value] ->
        if offered?(key, records, site_id),
          do: holds(%{"field" => key, "op" => "is", "value" => value}, records, site_id),
          else: expr(false)

      _no_pick ->
        nil
    end
  end

  defp offered?(key, records, site_id) do
    Enum.any?(
      Fields.all(site_id),
      &(&1.key == key and &1.record in records and :filter in &1.places)
    )
  end

  defp asked(%{kind: "yes_no"}, _input, _site_id) do
    %{kind: :choice, ops: [is()], choices: [{gettext("yes"), "yes"}, {gettext("no"), "no"}]}
  end

  defp asked(%{kind: "date"}, _input, _site_id) do
    %{
      kind: :number,
      min: 1,
      max: @most_days,
      unit: gettext("days"),
      ops: [
        {gettext("is in the last"), "last"},
        {gettext("is longer ago than"), "before"},
        {gettext("is in the next"), "next"}
      ]
    }
  end

  defp asked(%{kind: "amount"}, _input, site_id) do
    currency = Stores.currencies([site_id])[site_id]
    %{kind: :money, currency: currency, min: Amount.least(currency), ops: under_or_over()}
  end

  defp asked(%{sorts_as: :number}, _input, _site_id),
    do: Map.merge(@number, %{kind: :number, ops: under_or_over()})

  defp asked(_field, %{as: :choice, choices: choices}, _site_id),
    do: %{kind: :choice, choices: choices, ops: [is(), {gettext("is not"), "not"}]}

  defp asked(%{kind: kind}, _input, _site_id) when kind in ["link", "file"],
    do: %{kind: :none, ops: [{gettext("is filled in"), "filled"}]}

  defp asked(_field, _input, _site_id),
    do: %{kind: :text, ops: [{gettext("contains"), "has"}, is()]}

  defp is, do: {gettext("is"), "is"}
  defp under_or_over, do: [{gettext("is under"), "under"}, {gettext("is over"), "over"}]

  @doc """
  The condition as an expression over a record of one of `records`. For a product, a field of its variants asks whether one of
  them fits.
  """
  @spec holds(map(), [atom()], String.t()) :: term()
  def holds(%{"field" => key, "op" => op} = condition, records, site_id) do
    case Enum.find(Fields.all(site_id), &(&1.key == key and &1.record in records)) do
      nil -> expr(false)
      field -> asked_of(field, op, condition["value"])
    end
  end

  def holds(_unknown, _records, _site_id), do: expr(false)

  defp asked_of(%{kind: "yes_no"} = field, _is, answer) when answer in ["yes", "no"],
    do: found(field, expr(words == "true"), answer == "yes")

  defp asked_of(field, op, value) do
    case fits(field, op, value) do
      nil -> expr(false)
      fits -> found(field, fits, op != "not")
    end
  end

  defp found(field, fits, true), do: found(field, fits)

  defp found(field, fits, false) do
    one = found(field, fits)
    expr(not (^one))
  end

  defp found(%{id: id, record: :variant}, fits),
    do: expr(exists(variants.field_values, field_id == ^id and ^fits))

  defp found(%{id: id}, fits), do: expr(exists(field_values, field_id == ^id and ^fits))

  defp fits(%{kind: "date"}, op, days), do: day(op, Condition.number(%{}, days))

  defp fits(%{kind: "amount"}, op, value) do
    with %Money{amount: amount} <- Amount.held(value), do: compared(op, amount)
  end

  defp fits(%{sorts_as: :number}, op, value) do
    with %Decimal{} = number <- Condition.number(@number, value), do: compared(op, number)
  end

  defp fits(_field, "filled", _value), do: expr(true)

  defp fits(_field, "has", "" <> word), do: expr(contains(words, ^String.downcase(word)))

  defp fits(_field, op, "" <> value) when op in ["is", "not"],
    do: expr(words == ^(value |> String.downcase() |> String.slice(0, 300)))

  defp fits(_field, _op, _value), do: nil

  defp compared("under", number), do: expr(number < ^number)
  defp compared("over", number), do: expr(number > ^number)
  defp compared(_op, _number), do: nil

  defp day(_op, nil), do: nil

  defp day(op, days) do
    today = Date.utc_today()
    ago = today |> Date.add(-days) |> Date.to_iso8601()
    ahead = today |> Date.add(days) |> Date.to_iso8601()
    today = Date.to_iso8601(today)

    case op do
      "last" -> expr(words >= ^ago and words <= ^today)
      "before" -> expr(words < ^ago)
      "next" -> expr(words >= ^today and words <= ^ahead)
      _unknown -> nil
    end
  end
end
