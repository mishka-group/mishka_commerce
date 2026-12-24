# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.RuleRows do
  @moduledoc """
  Conditions a person builds row by row, "What, How, value": the rules of a collection, a segment, a
  discount's limits, the "if" of a rule. The field is a `{:array, :map}` attribute, a row
  `%{"field" => "total", "op" => "at_least", "value" => 5000}`.

      field :conditions, MishkaCommerceWeb.FieldTypes.RuleRows do
        options &MyArea.conditions/1

        ui do
          label fn -> dgettext("mishka_gervaz", "Conditions") end
          extra %{most: 3, joined: gettext_noop("And")}
        end
      end

  `options` are the things that can be asked about, a list of maps, read with the form's state:

      %{key: "total", label: gettext("Order total"), kind: :money, currency: "USD",
        ops: [{gettext("is at least"), "at_least"}, {gettext("is below"), "below"}]}
      %{key: "tag", label: gettext("Tag"), kind: :text, ops: [...]}
      %{key: "country", label: gettext("Country"), kind: :choice, choices: [{"Germany", "DE"}], ops: [...]}
      %{key: "first", label: gettext("First order"), kind: :none}

  `:kind` is what the value is: `:money` (kept in the smallest unit), `:number` (with a `:unit` and
  `:decimals`, 0 unless said, 2 at most), `:text`, `:choice` or `:none` (nothing to fill in). How to compare
  and what to type follow what is asked about. `:most` in `extra` is the most rows (20), and `says: :steps` is for rows that are
  what to do and not what to ask: the "then" of a rule.

  A row that is not right stays as it was typed, with a sentence under that row. A row that names nothing
  known is not taken. A new row with nothing in it is dropped on save.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Helpers.TypedNumber
  alias MishkaCommerceWeb.FieldTypes.{Money, Options}
  alias MishkaCommerceWeb.UIAdapter
  alias MishkaGervaz.Form.Types.Field.KeyList

  @most 20

  @impl true
  def render(assigns, field) do
    conditions = Options.read(field, assigns.state)

    rows =
      assigns.value
      |> KeyList.rows()
      |> Enum.with_index()
      |> Enum.map(fn {row, index} -> drawn(row, index, conditions, assigns) end)

    assigns =
      assign(assigns,
        rows: rows,
        whats: Enum.map(conditions, &{&1.label, &1.key}),
        most: assigns.extra[:most] || @most,
        joined: assigns.extra[:joined],
        says: assigns.extra[:says],
        field: field.name
      )

    ~H"""
    <div id={@id} role="group" aria-labelledby={@label_id} data-role="commerce-rule-rows">
      <UIAdapter.hidden_input :if={!@disabled} name={@name <> "[none][field]"} value="" />
      <div :for={row <- @rows} class="mb-2.5" data-row={row.index}>
        <div
          :if={row.index > 0 and @joined}
          class="mb-1.5 text-[11.5px] font-bold text-[#6f6d68]"
        >
          {Gettext.gettext(MishkaCmsCore.Gettext, @joined)}
        </div>
        <div class="flex flex-wrap items-start gap-2">
          <UIAdapter.hidden_input name={row.input <> "[was]"} value={row.what.key} />
          <div class="min-w-0 flex-[1_1_150px]">
            <UIAdapter.select
              id={row.id <> "-field"}
              name={row.input <> "[field]"}
              value={row.what.key}
              options={@whats}
              prompt={nil}
              disabled={@disabled}
              aria-label={what_label(@says, row.index + 1)}
            />
          </div>
          <div :if={row.ops != []} class="min-w-0 flex-[1_1_120px]">
            <UIAdapter.select
              id={row.id <> "-op"}
              name={row.input <> "[op]"}
              value={row.op}
              options={row.ops}
              prompt={nil}
              disabled={@disabled}
              aria-label={gettext("How condition {$number} compares", number: row.index + 1)}
            />
          </div>
          <div class="min-w-0 flex-[1_1_130px]">
            <.answer row={row} disabled={@disabled} says={@says} />
          </div>
          <UIAdapter.remove_row
            :if={!@disabled}
            label={remove_label(@says, row.index + 1)}
            phx-click="remove_nested"
            phx-value-field={@field}
            phx-value-index={row.index}
            phx-target={@myself}
          />
        </div>
        <div :if={row.problem} class="mt-1" id={row.id <> "-problem"}>
          <UIAdapter.field_error errors={[row.problem]} />
        </div>
      </div>
      <UIAdapter.add_row
        :if={!@disabled and length(@rows) < @most}
        label={if @says == :steps, do: gettext("Add a step"), else: gettext("Add a condition")}
        phx-click="add_nested"
        phx-value-field={@field}
        phx-target={@myself}
      />
    </div>
    """
  end

  defp what_label(:steps, number), do: gettext("What step {$number} does", number: number)

  defp what_label(_asks, number),
    do: gettext("What condition {$number} looks at", number: number)

  defp remove_label(:steps, number), do: gettext("Remove step {$number}", number: number)
  defp remove_label(_asks, number), do: gettext("Remove condition {$number}", number: number)

  defp answer(%{row: %{what: %{kind: :none}}} = assigns) do
    ~H"""
    <p class="m-0 py-[11px] text-[12px] font-medium text-[#6f6d68]">
      {gettext("Nothing more to fill in.")}
    </p>
    """
  end

  defp answer(%{row: %{what: %{kind: :choice}}} = assigns) do
    ~H"""
    <UIAdapter.select
      id={@row.id <> "-value"}
      name={@row.input <> "[value]"}
      value={@row.value}
      options={@row.what.choices}
      prompt={nil}
      disabled={@disabled}
      aria-label={said(@says, @row)}
    />
    """
  end

  defp answer(%{row: %{what: %{kind: :money}}} = assigns) do
    ~H"""
    <UIAdapter.money_input
      id={@row.id <> "-value"}
      name={@row.input <> "[value]"}
      value={Money.text(@row.value, @row.what.currency)}
      currency={@row.what.currency}
      label={said(@says, @row)}
      described_by={@row.problem && @row.id <> "-problem"}
      disabled={@disabled}
    />
    """
  end

  defp answer(assigns) do
    ~H"""
    <span class="flex items-center gap-2">
      <span class="min-w-0 flex-1">
        <UIAdapter.text_input
          id={@row.id <> "-value"}
          name={@row.input <> "[value]"}
          value={typed(@row.value)}
          inputmode={if @row.what.kind == :number, do: "decimal"}
          maxlength={200}
          disabled={@disabled}
          aria-label={said(@says, @row)}
          phx_debounce={300}
        />
      </span>
      <span :if={@row.what[:unit]} class="flex-none text-xs font-semibold text-[#6f6d68]">
        {@row.what.unit}
      </span>
    </span>
    """
  end

  defp said(:steps, row), do: gettext("The value of step {$number}", number: row.index + 1)

  defp said(_asks, row),
    do: gettext("The value of condition {$number}", number: row.index + 1)

  defp drawn(row, index, conditions, assigns) do
    what = Enum.find(conditions, List.first(conditions), &(&1.key == row["field"]))
    ops = what[:ops] || []

    %{
      index: index,
      id: "#{assigns.id}-#{index}",
      input: "#{assigns.name}[#{index}]",
      what: what,
      ops: ops,
      op: row["op"] || first(ops),
      value: row["value"],
      problem: row["problem"]
    }
  end

  @impl true
  def parse_params(value, %{options: conditions} = config) do
    value
    |> KeyList.rows()
    |> Enum.filter(&is_map/1)
    |> Enum.take(@most + 1)
    |> Enum.flat_map(&read(&1, conditions, config[:keep_blank] == true))
  end

  # The marker that lets the list be emptied, and a row of nothing known.
  defp read(%{"field" => ""}, _conditions, _open?), do: []
  defp read(row, _conditions, true) when map_size(row) == 0, do: [row]
  defp read(row, _conditions, false) when map_size(row) == 0, do: []

  defp read(row, conditions, open?) do
    case Enum.find(conditions, &(&1.key == row["field"])) do
      nil ->
        []

      what ->
        ops = Enum.map(what[:ops] || [], fn {_label, op} -> op end)
        op = if row["op"] in ops, do: row["op"], else: List.first(ops)
        kept = if row["was"] in [nil, what.key], do: row["value"], else: nil

        [what.key |> held(op) |> valued(what, kept, open?)]
    end
  end

  defp held(key, nil), do: %{"field" => key}
  defp held(key, op), do: %{"field" => key, "op" => op}

  defp valued(row, %{kind: :none}, _value, _open?), do: row

  defp valued(row, what, value, open?) do
    case answered(what, value) do
      {:ok, nil} when open? ->
        Map.put(row, "value", nil)

      {:ok, nil} ->
        Map.merge(row, %{
          "value" => nil,
          "problem" => gettext("Fill in the value, or remove this line.")
        })

      {:ok, answer} ->
        Map.put(row, "value", answer)

      {:error, sentence} ->
        Map.merge(row, %{"value" => typed(value), "problem" => sentence})
    end
  end

  defp answered(%{kind: :money} = what, value),
    do: value |> Money.read(bounds(what)) |> kept()

  defp answered(%{kind: :choice, choices: choices}, value) do
    values = Enum.map(choices, fn {_label, choice} -> choice end)
    {:ok, if(value in values, do: value, else: List.first(values))}
  end

  defp answered(%{kind: :text}, value) when is_binary(value) do
    case String.trim(value) do
      "" -> {:ok, nil}
      text -> {:ok, String.slice(text, 0, 200)}
    end
  end

  defp answered(%{kind: :number}, value) when is_integer(value), do: {:ok, value}

  defp answered(%{kind: :number} = what, value) when is_binary(value) do
    case String.trim(value) do
      "" -> {:ok, nil}
      text -> text |> TypedNumber.read(decimals: what[:decimals] || 0) |> counted(what)
    end
  end

  defp answered(_what, _nothing), do: {:ok, nil}

  defp bounds(what), do: what |> Map.take([:currency, :min, :max]) |> Map.to_list()

  defp kept({:ok, nil}), do: {:ok, nil}
  defp kept({:ok, amount}), do: {:ok, Amount.kept(amount)}
  defp kept({:error, sentence}), do: {:error, sentence}

  defp counted({:ok, number}, what) do
    cond do
      less?(number, what[:min]) ->
        {:error, gettext("{$least} or more.", least: Localized.number(what.min))}

      more?(number, what[:max]) ->
        {:error, gettext("{$most} or less.", most: Localized.number(what.max))}

      Decimal.integer?(number) ->
        {:ok, Decimal.to_integer(number)}

      true ->
        {:ok, Decimal.to_string(number, :normal)}
    end
  end

  defp counted({:error, :negative}, _what),
    do: {:error, gettext("A number cannot be below zero here.")}

  defp counted({:error, :too_large}, _what), do: {:error, gettext("This number is too large.")}

  defp counted({:error, :too_many_decimals}, what) do
    case what[:decimals] || 0 do
      0 -> {:error, gettext("A whole number, with no decimals.")}
      _some -> {:error, gettext("Fewer decimals, please.")}
    end
  end

  defp counted({:error, :not_a_number}, _what), do: {:error, gettext("Type a number in digits.")}

  defp less?(_number, nil), do: false
  defp less?(number, least), do: Decimal.lt?(number, least)
  defp more?(_number, nil), do: false
  defp more?(number, most), do: Decimal.gt?(number, most)

  defp first([]), do: nil
  defp first([{_label, op} | _ops]), do: op

  # A number with decimals is kept as "2.5" and typed as the reader's language writes it.
  defp typed(value) when is_binary(value) do
    {decimal, _group} = TypedNumber.marks()

    if value =~ ~r/\A\d+\.\d{1,2}\z/, do: String.replace(value, ".", decimal), else: value
  end

  defp typed(value) when is_integer(value), do: to_string(value)
  defp typed(_nothing), do: nil

  @impl true
  def validate(rows, _config) when is_list(rows) do
    cond do
      length(rows) > @most ->
        {:error,
         gettext(
           ".input {$most :number}\n.match $most\none {{{$most} condition at most.}}\n* {{{$most} conditions at most.}}",
           most: @most
         )}

      Enum.any?(rows, &is_map_key(&1, "problem")) ->
        {:error, gettext("A condition needs another look.")}

      true ->
        {:ok, rows}
    end
  end

  def validate(value, _config), do: {:ok, value}

  @impl true
  def default_ui, do: %{type: :rule_rows}

  @doc "The conditions as one sentence each: \"Order total is at least $50.00\"."
  @spec shown(term(), map(), map()) :: String.t() | nil
  def shown(value, field, state) do
    conditions = Options.read(field, state)

    value
    |> KeyList.rows()
    |> Enum.flat_map(fn row ->
      case Enum.find(conditions, &(&1.key == row["field"])) do
        nil -> []
        what -> [sentence(what, row)]
      end
    end)
    |> case do
      [] -> nil
      sentences -> Enum.join(sentences, "\n")
    end
  end

  defp sentence(what, row) do
    [what.label, named(what[:ops] || [], row["op"]), answer_text(what, row["value"])]
    |> Enum.filter(& &1)
    |> Enum.join(" ")
  end

  defp answer_text(%{kind: :choice, choices: choices}, value), do: named(choices, value)

  defp answer_text(%{kind: :money}, %{"amount" => _amount} = value),
    do: with(amount when not is_nil(amount) <- Amount.held(value), do: Amount.words(amount))

  defp answer_text(what, value) do
    case typed(value) do
      nil -> nil
      text -> Enum.join([text | List.wrap(what[:unit])], " ")
    end
  end

  defp named(pairs, value),
    do: Enum.find_value(pairs, fn {label, one} -> if one == value, do: label end)
end
