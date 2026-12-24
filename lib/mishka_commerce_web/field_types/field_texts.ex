# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.FieldTexts do
  @moduledoc """
  What a custom field is called in the other languages of its site, and each of its choices
  (`MishkaCommerce.Custom.Field`, `texts`).

      field :texts, MishkaCommerceWeb.FieldTypes.FieldTexts do
        options &FieldWords.languages/1
      end

  `options` are the languages, `%{code: "fa", label: "Persian", choices: ["Oat", "Moss"]}`. The value is a list,
  `[%{"language" => "fa", "name" => "لعاب", "choices" => %{"Oat" => "جو"}}]`. A box posts the choice it is for beside its words, so
  a choice that is renamed or moved in the same form never gets the words of another.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FieldTypes.Options
  alias MishkaCommerceWeb.UIAdapter

  @impl true
  def render(assigns, field) do
    held = if is_list(assigns.value), do: assigns.value, else: []

    rows =
      for %{code: code, label: label, choices: choices} <- Options.read(field, assigns.state) do
        text = Enum.find(held, %{}, &(&1["language"] == code))
        words = text["choices"] || %{}

        %{
          code: code,
          label: label,
          name: text["name"],
          choices: Enum.with_index(choices, &%{of: &1, at: &2, words: words[&1]})
        }
      end

    assigns = assign(assigns, :rows, rows)

    ~H"""
    <div
      id={@id}
      role="group"
      aria-labelledby={@label_id}
      class="flex flex-col gap-3"
      data-role="commerce-field-texts"
    >
      <div :for={row <- @rows} class="flex flex-col gap-2" lang={row.code}>
        <label for={"#{@id}-#{row.code}-name"} class="text-[12px] font-bold text-[#3a382f]">
          {gettext("Name in {$language}", language: row.label)}
        </label>
        <UIAdapter.text_input
          id={"#{@id}-#{row.code}-name"}
          name={"#{@name}[#{row.code}][name]"}
          value={row.name}
          maxlength={40}
          dir="auto"
          disabled={@disabled}
          phx_debounce={300}
        />
        <div :for={choice <- row.choices} class="flex items-center gap-2">
          <label
            for={"#{@id}-#{row.code}-#{choice.at}"}
            class="w-[110px] flex-none truncate text-[11.5px] font-semibold text-[#6f6d68]"
          >
            <bdi>{choice.of}</bdi>
          </label>
          <UIAdapter.hidden_input
            name={"#{@name}[#{row.code}][choices][#{choice.at}][of]"}
            value={choice.of}
          />
          <span class="min-w-0 flex-1">
            <UIAdapter.text_input
              id={"#{@id}-#{row.code}-#{choice.at}"}
              name={"#{@name}[#{row.code}][choices][#{choice.at}][said]"}
              value={choice.words}
              maxlength={30}
              dir="auto"
              disabled={@disabled}
              phx_debounce={300}
            />
          </span>
        </div>
      </div>
    </div>
    """
  end

  @impl true
  def parse_params(%{} = given, %{options: languages}) do
    for %{code: code} <- languages,
        %{} = words <- [given[code]],
        text = %{
          "language" => code,
          "name" => typed(words["name"]),
          "choices" => choices(words["choices"])
        },
        text["name"] != nil or text["choices"] != %{},
        do: text
  end

  def parse_params(given, _config) when is_list(given), do: given
  def parse_params(_nothing, _config), do: []

  defp choices(%{} = boxes) do
    for {_at, %{"of" => choice, "said" => said}} <- boxes,
        is_binary(choice),
        words = typed(said),
        into: %{},
        do: {choice, String.slice(words, 0, 30)}
  end

  defp choices(_none), do: %{}

  defp typed(text) when is_binary(text) do
    case String.trim(text) do
      "" -> nil
      text -> text
    end
  end

  defp typed(_nothing), do: nil

  @impl true
  def validate(texts, _config), do: {:ok, texts}

  @impl true
  def default_ui, do: %{type: :field_texts}
end
