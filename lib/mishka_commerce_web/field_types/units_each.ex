# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.UnitsEach do
  @moduledoc """
  A number of units for each of the things another field has picked: the variants of a batch. The value is a map of
  units by id.

      field :units_of, MishkaCommerceWeb.FieldTypes.UnitsEach do
        virtual true
        options &MyArea.picked/1
      end

  `options` are what is picked, `{label, id}`, read with the form's state. A thing that was just picked starts at `extra`'s
  `:start` (12), and one that is picked no more is not sent. `:least` and `:most` in `extra` are the bounds of one (1 and 9,999). A number
  that is not right stays as it was typed, and the field says whose it is.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.TypedNumber
  alias MishkaCommerceWeb.FieldTypes.Options
  alias MishkaCommerceWeb.UIAdapter

  @start 12
  @most 9_999

  @impl true
  def render(assigns, field) do
    units = if is_map(assigns.value), do: assigns.value, else: %{}
    start = assigns.extra[:start] || @start

    rows =
      for {label, id} <- Options.read(field, assigns.state),
          do: %{id: id, label: label, units: Map.get(units, id, start)}

    assigns = assign(assigns, rows: rows)

    ~H"""
    <div id={@id} role="group" aria-labelledby={@label_id} data-role="commerce-units-each">
      <label
        :for={row <- @rows}
        for={"#{@id}-#{row.id}"}
        class="flex items-center gap-3 border-b border-[#f0efea] py-2 last:border-0"
      >
        <span class="min-w-0 flex-1 text-[12.5px] font-semibold [overflow-wrap:anywhere] text-[#3a382f]">
          {row.label}
        </span>
        <span class="w-[104px] flex-none">
          <UIAdapter.text_input
            id={"#{@id}-#{row.id}"}
            name={"#{@name}[#{row.id}]"}
            value={row.units}
            inputmode="numeric"
            maxlength={8}
            disabled={@disabled}
            phx_debounce={300}
          />
        </span>
      </label>
    </div>
    """
  end

  @impl true
  def parse_params(%{} = value, %{options: picked}) do
    for {_label, id} <- picked, units = value[id], into: %{}, do: {id, read(units)}
  end

  def parse_params(_nothing, _config), do: %{}

  defp read(units) when is_binary(units) do
    case TypedNumber.read(units, decimals: 0) do
      {:ok, number} -> Decimal.to_integer(number)
      {:error, _wrong} -> units
    end
  end

  defp read(units), do: units

  @impl true
  def validate(%{} = value, config) do
    least = get_in(config, [:ui, :extra, :least]) || 1
    most = get_in(config, [:ui, :extra, :most]) || @most

    case Enum.find(value, fn {_id, units} ->
           not (is_integer(units) and units >= least and units <= most)
         end) do
      nil ->
        {:ok, value}

      {id, _units} ->
        {:error,
         gettext("{$name}: a whole number from {$least} to {$most}.",
           name: name(config[:options], id),
           least: Localized.number(least),
           most: Localized.number(most)
         )}
    end
  end

  def validate(value, _config), do: {:ok, value}

  defp name(picked, id) when is_list(picked),
    do: Enum.find_value(picked, id, fn {label, one} -> if one == id, do: label end)

  defp name(_unread, id), do: id

  @impl true
  def default_ui, do: %{type: :units_each}
end
