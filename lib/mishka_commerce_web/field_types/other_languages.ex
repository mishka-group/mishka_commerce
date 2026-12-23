# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.OtherLanguages do
  @moduledoc """
  The words of a thing in the languages of its store beside the main one, a box or two for each. The value is a list:
  `[%{"language" => "fa", "name" => "…", "note" => "…"}]`.

      field :texts, MishkaCommerceWeb.FieldTypes.OtherLanguages do
        options &MyArea.other_languages/1

        ui do
          extra %{name: 40, note: 140}
        end
      end

  `options` are the languages, `{name, code}`, read with the form's state; with none the field draws nothing, so give it a
  `visible` as well. `extra` has the most letters of each word, and a form without `note` asks for the name alone and keeps the
  note a language has.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Catalogue.Helpers.CollectionWords
  alias MishkaCommerceWeb.FieldTypes.Options
  alias MishkaCommerceWeb.UIAdapter

  @impl true
  def render(assigns, field) do
    held = if is_list(assigns.value), do: assigns.value, else: []

    rows =
      for {label, code} <- Options.read(field, assigns.state) do
        text = Enum.find(held, %{}, &(CollectionWords.language(&1) == code))

        %{
          code: code,
          label: label,
          name: CollectionWords.word(text, :name),
          note: CollectionWords.word(text, :note)
        }
      end

    assigns = assign(assigns, rows: rows)

    ~H"""
    <div
      id={@id}
      role="group"
      aria-labelledby={@label_id}
      class="flex flex-col gap-3"
      data-role="commerce-other-languages"
    >
      <div :for={row <- @rows} class="flex flex-col gap-1.5" lang={row.code}>
        <label for={"#{@id}-#{row.code}-name"} class="text-[12px] font-bold text-[#3a382f]">
          {gettext("Name in {$language}", language: row.label)}
        </label>
        <UIAdapter.text_input
          id={"#{@id}-#{row.code}-name"}
          name={"#{@name}[#{row.code}][name]"}
          value={row.name}
          maxlength={@extra[:name]}
          dir="auto"
          disabled={@disabled}
          phx_debounce={300}
        />
        <label
          :if={@extra[:note]}
          for={"#{@id}-#{row.code}-note"}
          class="mt-1 text-[12px] font-bold text-[#3a382f]"
        >
          {gettext("Line under the name in {$language}", language: row.label)}
        </label>
        <UIAdapter.text_input
          :if={@extra[:note]}
          id={"#{@id}-#{row.code}-note"}
          name={"#{@name}[#{row.code}][note]"}
          value={row.note}
          maxlength={@extra[:note]}
          dir="auto"
          disabled={@disabled}
          phx_debounce={300}
        />
      </div>
    </div>
    """
  end

  @impl true
  def parse_params(%{} = given, %{options: languages}) do
    for {_label, code} <- languages,
        %{} = words <- [given[code]],
        text = %{
          "language" => code,
          "name" => typed(words["name"]),
          "note" => typed(words["note"])
        },
        text["name"] != nil or text["note"] != nil,
        do: text
  end

  def parse_params(given, _config) when is_list(given), do: given
  def parse_params(_nothing, _config), do: []

  defp typed(text) when is_binary(text) do
    case String.trim(text) do
      "" -> nil
      text -> text
    end
  end

  defp typed(_nothing), do: nil

  @impl true
  def validate(texts, config) when is_list(texts) do
    extra = get_in(config, [:ui, :extra]) || %{}

    case Enum.find(texts, &long?(&1, extra)) do
      nil ->
        {:ok, texts}

      text ->
        code = CollectionWords.language(text)

        {:error,
         gettext("{$language}: that is too long.", language: named(config[:options], code))}
    end
  end

  def validate(texts, _config), do: {:ok, texts}

  defp long?(text, extra) do
    Enum.any?([:name, :note], fn key ->
      word = CollectionWords.word(text, key)
      is_binary(word) and is_integer(extra[key]) and String.length(word) > extra[key]
    end)
  end

  defp named(languages, code) when is_list(languages),
    do: Enum.find_value(languages, code, fn {label, one} -> one == code && label end)

  defp named(_unread, code), do: code

  @impl true
  def default_ui, do: %{type: :other_languages}
end
