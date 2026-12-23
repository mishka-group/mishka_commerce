# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.PriceSteps do
  @moduledoc """
  A price for each size of cart, row by row: "from $50.00 it costs $3.00". The field is a list of
  `%{"from" => from, "price" => price}`, each amount as `MishkaCommerce.Amount.kept/1` keeps it.

      field :steps, MishkaCommerceWeb.FieldTypes.PriceSteps do
        options fn state -> [currency: FormStore.currency(state), cart: 999_999, price: 99_999] end
      end

  `options` are the `:currency`, and the most a `:cart` and a `:price` may be. A row that is not right
  stays as it was typed with a sentence under it, and a new row with nothing in it is dropped on save. The rows are drawn
  the same with names of text and of atoms, which is what the guarded struct of a resource makes of them.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerceWeb.FieldTypes.{Money, Options}
  alias MishkaCommerceWeb.UIAdapter
  alias MishkaGervaz.Form.Types.Field.KeyList

  @most 6

  @impl true
  def render(assigns, field) do
    currency = Options.read(field, assigns.state)[:currency]

    rows =
      assigns.value
      |> KeyList.rows()
      |> Enum.with_index(fn row, index -> drawn(row, index, currency, assigns) end)

    assigns = assign(assigns, rows: rows, currency: currency, field: field.name, most: @most)

    ~H"""
    <div id={@id} role="group" aria-labelledby={@label_id} data-role="commerce-price-steps">
      <UIAdapter.hidden_input :if={!@disabled} name={@name <> "[none][none]"} value="" />
      <div :for={row <- @rows} class="mb-2.5" data-row={row.index}>
        <div class="flex flex-wrap items-center gap-2">
          <span class="flex-none text-xs font-semibold text-[#6f6d68]">{gettext("From")}</span>
          <UIAdapter.money_input
            id={row.id <> "-from"}
            name={row.input <> "[from]"}
            value={row.from}
            currency={@currency}
            label={gettext("Row {$number}: from which cart on", number: row.index + 1)}
            described_by={row.problem && row.id <> "-problem"}
            disabled={@disabled}
            class="min-w-0 flex-[1_1_120px]"
          />
          <span class="flex-none text-xs font-semibold text-[#6f6d68]">{gettext("it costs")}</span>
          <UIAdapter.money_input
            id={row.id <> "-price"}
            name={row.input <> "[price]"}
            value={row.price}
            currency={@currency}
            label={gettext("Row {$number}: what the delivery costs", number: row.index + 1)}
            described_by={row.problem && row.id <> "-problem"}
            disabled={@disabled}
            class="min-w-0 flex-[1_1_120px]"
          />
          <UIAdapter.remove_row
            :if={!@disabled}
            label={gettext("Remove row {$number}", number: row.index + 1)}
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
        label={gettext("Add a cart amount")}
        phx-click="add_nested"
        phx-value-field={@field}
        phx-target={@myself}
      />
    </div>
    """
  end

  defp drawn(row, index, currency, assigns) do
    row = Shapes.to_data(row)

    %{
      index: index,
      id: "#{assigns.id}-#{index}",
      input: "#{assigns.name}[#{index}]",
      from: Money.text(row["from"], currency),
      price: Money.text(row["price"], currency),
      problem: row["problem"]
    }
  end

  @impl true
  def parse_params(value, %{options: options} = config) do
    value
    |> KeyList.rows()
    |> Enum.filter(&is_map/1)
    |> Enum.take(@most)
    |> Enum.flat_map(&read(&1, options, config[:keep_blank] == true))
  end

  defp read(%{"none" => _marker}, _options, _open?), do: []

  defp read(row, options, open?) do
    typed = Map.take(row, ["from", "price"])

    case {amount(typed["from"], options, :cart), amount(typed["price"], options, :price)} do
      {{:ok, nil}, {:ok, nil}} -> if(open?, do: [%{}], else: [])
      {{:ok, from}, {:ok, price}} -> [whole(from, price, open?)]
      {{:error, sentence}, _price} -> [Map.put(typed, "problem", sentence)]
      {_from, {:error, sentence}} -> [Map.put(typed, "problem", sentence)]
    end
  end

  defp whole(from, price, open?) do
    row = %{"from" => kept(from), "price" => kept(price)}

    if open? or (from && price),
      do: row,
      else: Map.put(row, "problem", gettext("Fill in both amounts, or remove this row."))
  end

  defp amount(typed, options, what),
    do: Money.read(typed, kept: :amount, currency: options[:currency], max: options[what])

  defp kept(nil), do: nil
  defp kept(amount), do: Amount.kept(amount)

  @impl true
  def validate(rows, _config) do
    if Enum.any?(rows, &is_map_key(&1, "problem")),
      do: {:error, gettext("A row needs another look.")},
      else: {:ok, rows}
  end

  @impl true
  def default_ui, do: %{type: :price_steps}
end
