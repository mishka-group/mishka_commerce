# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.TypeFields do
  @moduledoc """
  The fields of a record type, row by row: what each is called and what its values are (`MishkaCommerce.Custom.RecordType`). The
  value is `[%{"key" => "height", "name" => "Height", "kind" => "number"}]`.

      field :fields, MishkaCommerceWeb.FieldTypes.TypeFields do
        options &FieldWords.type_kinds/1
      end

  `options` are the kinds, `{label, key}`. A row that was saved keeps its key and its kind, so what the records hold in it stays
  readable. A new row with no name is dropped on save.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerceWeb.FieldTypes.Options
  alias MishkaCommerceWeb.UIAdapter
  alias MishkaGervaz.Form.Types.Field.KeyList

  @most 12

  @impl true
  def render(assigns, field) do
    kinds = Options.read(field, assigns.state)

    rows =
      assigns.value
      |> KeyList.rows()
      |> Enum.with_index(fn row, index ->
        row = Shapes.to_data(row)

        %{
          index: index,
          id: "#{assigns.id}-#{index}",
          input: "#{assigns.name}[#{index}]",
          key: row["key"],
          name: row["name"],
          kind: row["kind"] || "text"
        }
      end)

    assigns = assign(assigns, rows: rows, kinds: kinds, most: @most, field: field.name)

    ~H"""
    <div id={@id} role="group" aria-labelledby={@label_id} data-role="commerce-type-fields">
      <UIAdapter.hidden_input :if={!@disabled} name={@name <> "[none][none]"} value="" />
      <div :for={row <- @rows} class="mb-2.5 flex flex-wrap items-start gap-2" data-row={row.index}>
        <UIAdapter.hidden_input :if={row.key} name={row.input <> "[key]"} value={row.key} />
        <div class="min-w-0 flex-[1_1_180px]">
          <UIAdapter.text_input
            id={row.id <> "-name"}
            name={row.input <> "[name]"}
            value={row.name}
            maxlength={30}
            placeholder={gettext("Name, such as Height")}
            aria-label={gettext("Name of field {$number}", number: row.index + 1)}
            dir="auto"
            disabled={@disabled}
            phx_debounce={300}
          />
        </div>
        <div class="min-w-0 flex-[1_1_130px]">
          <UIAdapter.hidden_input :if={row.key} name={row.input <> "[kind]"} value={row.kind} />
          <UIAdapter.select
            id={row.id <> "-kind"}
            name={if row.key, do: nil, else: row.input <> "[kind]"}
            value={row.kind}
            options={@kinds}
            prompt={nil}
            disabled={@disabled or row.key != nil}
            aria-label={gettext("Kind of field {$number}", number: row.index + 1)}
          />
        </div>
        <UIAdapter.remove_row
          :if={!@disabled}
          label={gettext("Remove field {$number}", number: row.index + 1)}
          phx-click="remove_nested"
          phx-value-field={@field}
          phx-value-index={row.index}
          phx-target={@myself}
        />
      </div>
      <UIAdapter.add_row
        :if={!@disabled and length(@rows) < @most}
        label={gettext("Add a field")}
        phx-click="add_nested"
        phx-value-field={@field}
        phx-target={@myself}
      />
    </div>
    """
  end

  @impl true
  def parse_params(value, config) do
    open? = config[:keep_blank] == true

    value
    |> KeyList.rows()
    |> Enum.filter(&is_map/1)
    |> Enum.take(@most + 1)
    |> Enum.flat_map(&(&1 |> Shapes.to_data() |> read(open?)))
  end

  defp read(%{"none" => _marker}, _open?), do: []

  defp read(row, open?) do
    kept =
      row
      |> Map.take(["key", "name", "kind"])
      |> Map.filter(fn {_part, said} -> is_binary(said) end)

    if open? or String.trim(kept["name"] || "") != "", do: [kept], else: []
  end

  @impl true
  def validate(rows, _config), do: {:ok, rows}

  @impl true
  def default_ui, do: %{type: :type_fields}
end
