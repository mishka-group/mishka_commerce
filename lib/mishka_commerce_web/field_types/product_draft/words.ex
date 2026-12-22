# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.ProductDraft.Words do
  @moduledoc """
  The name, the tagline and the description of a product in each language of the store. Every language is in the form and one is
  shown, so a change of language never loses a word. A language is written from its own side, right to left where it is.

  Under the texts stands what buyers of the language see now, in plain words, and the presses for it: fill the empty fields
  from the main language, and publish it or take it back. A missing text never stops a save, but the main name does.
  """

  use MishkaCommerceWeb.FieldTypes.ProductDraft

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerceWeb.Shared.Pages

  @impl true
  def render(assigns, _field) do
    about = Held.about(assigns.state)

    assigns =
      assign(assigns,
        about: about,
        main: List.first(about.languages),
        texts: Draft.held(assigns.state)["texts"],
        many?: match?([_main, _another | _more], about.languages)
      )

    ~H"""
    <div
      id={@id}
      tabindex="-1"
      data-heads-itself
      data-testid="commerce-editor-words"
      class="outline-none"
    >
      <div
        :for={language <- @about.languages}
        :if={words = @texts[language]}
        data-language={language}
        hidden={language != @about.language}
        class={language == @about.language && "flex flex-col gap-3.5"}
      >
        <div class="grid grid-cols-1 gap-3.5 sm:grid-cols-2">
          <.box
            assigns={assigns}
            language={language}
            word="name"
            words={words}
            label={name_label(language, @many?)}
            required={language == @main}
            placeholder={name_hint(language, @main)}
          />
          <.box
            assigns={assigns}
            language={language}
            word="tagline"
            words={words}
            label={gettext("Tagline, one line under the name")}
            placeholder={gettext("What makes it this one")}
          />
        </div>
        <.box
          assigns={assigns}
          language={language}
          word="description"
          words={words}
          label={gettext("Description")}
          rows={5}
          placeholder={gettext("What it is, what it is made of, how to care for it")}
          description={characters(words["description"])}
        />
        <.language_line
          :if={@many?}
          language={language}
          main={@main}
          words={words}
          myself={@myself}
          disabled={@disabled}
        />
      </div>
    </div>
    """
  end

  attr(:assigns, :map, required: true)
  attr(:language, :string, required: true)
  attr(:word, :string, required: true)
  attr(:words, :map, required: true)
  attr(:label, :string, required: true)
  attr(:required, :boolean, default: false)
  attr(:placeholder, :string, default: nil)
  attr(:description, :string, default: nil)
  attr(:rows, :integer, default: nil)
  attr(:prefix, :string, default: nil)

  @doc "The box of one word of a language, with its label, its help and what is wrong with it."
  def box(%{assigns: field, language: language, word: word} = assigns) do
    key = "#{language}.#{word}"
    id = cell_id(field.id, key)

    assigns =
      assign(assigns,
        field_id: id,
        input: %{
          id: id,
          name: input(field.state, ["texts", language, word]),
          value: assigns.words[word],
          placeholder: assigns.placeholder,
          rows: assigns.rows,
          prefix: assigns.prefix,
          dir: Languages.direction(language),
          disabled: field.disabled,
          __changed__: nil
        },
        wrong: wrong(field, key)
      )

    ~H"""
    <UIAdapter.field_wrapper
      for={@field_id}
      label={@label}
      required={@required}
      description={@description}
    >
      {if @rows, do: UIAdapter.textarea(@input), else: UIAdapter.text_input(@input)}
      <UIAdapter.field_error errors={@wrong} id={@field_id <> "-problem"} />
    </UIAdapter.field_wrapper>
    """
  end

  defp language_line(assigns) do
    assigns =
      assign(assigns,
        state: language_state(assigns.words, assigns.language, assigns.main),
        languages: Pages.path("/commerce/languages")
      )

    ~H"""
    <div
      class="flex flex-wrap items-center gap-2.5 rounded-[12px] border border-[#ecebe6] bg-[#faf9f6] px-3.5 py-2.5"
      data-testid={"commerce-editor-language-#{@language}"}
    >
      <UIAdapter.pill tone={tone(@state)} label={state_label(@state)} />
      <span class="min-w-0 flex-[1_1_240px] text-[11.5px] leading-[1.5] font-medium text-[#5c5a54]">
        {said(@state, @words, Languages.name(@language), Languages.name(@main))}
        <.link
          :if={@languages}
          navigate={@languages}
          class="font-bold text-[#4f4bcc] no-underline hover:underline"
        >
          {gettext("Languages of the store")}
        </.link>
      </span>
      <UIAdapter.button
        :if={@language != @main}
        icon="copy"
        label={gettext("Fill empty fields from {$language}", language: Languages.name(@main))}
        disabled={@disabled}
        phx-click="editor"
        phx-target={@myself}
        phx-value-op="fill"
        phx-value-language={@language}
        data-testid="commerce-editor-fill"
      />
      <UIAdapter.button
        :if={@state in [:live, :draft]}
        icon={if @state == :live, do: "pause", else: "check"}
        label={flip(@state, Languages.name(@language))}
        disabled={@disabled}
        phx-click="editor"
        phx-target={@myself}
        phx-value-op="language_state"
        phx-value-language={@language}
        phx-value-to={if @state == :live, do: "draft", else: "live"}
        data-testid="commerce-editor-language-state"
      />
    </div>
    """
  end

  @doc "How a language of the draft stands: `:main`, `:none` with no word in it, `:live` or `:draft`."
  @spec language_state(map(), String.t(), String.t()) :: :main | :none | :live | :draft
  def language_state(_words, main, main), do: :main

  def language_state(words, _language, _main) do
    cond do
      Enum.all?(Draft.words(), &Draft.blank?(words[&1])) -> :none
      words["state"] == "live" -> :live
      true -> :draft
    end
  end

  @doc "How many of the name and the description a language lacks."
  @spec lacks(map()) :: 0..2
  def lacks(words), do: Enum.count(["name", "description"], &Draft.blank?(words[&1]))

  @doc "The tone of a language's state."
  @spec tone(atom()) :: atom()
  def tone(:main), do: :info
  def tone(:live), do: :ok
  def tone(:draft), do: :warn
  def tone(:none), do: :mute

  defp state_label(:main), do: gettext("Main language")
  defp state_label(:live), do: gettext("Live")
  defp state_label(:draft), do: gettext("Draft")
  defp state_label(:none), do: gettext("Not translated")

  defp said(:main, _words, _language, main) do
    gettext(
      "{$main} is live when the product is live. A buyer whose language is not live sees this text.",
      main: main
    )
  end

  defp said(:live, _words, language, main) do
    gettext(
      "Buyers who read {$language} see this text. A field left empty shows the text in {$main}.",
      language: language,
      main: main
    )
  end

  defp said(:none, _words, language, main) do
    gettext(
      "Nothing is written in {$language} yet, so its buyers see the product in {$main}.",
      language: language,
      main: main
    )
  end

  defp said(:draft, _words, language, main) do
    gettext(
      "Buyers who read {$language} see the product in {$main} until you publish this text.",
      language: language,
      main: main
    )
  end

  defp flip(:live, _language), do: gettext("Set as draft")
  defp flip(:draft, language), do: gettext("Publish in {$language}", language: language)

  defp name_label(_language, false), do: gettext("Name")

  defp name_label(language, true),
    do: gettext("Name in {$language}", language: Languages.name(language))

  defp name_hint(main, main), do: gettext("Such as Stoneware mug")

  defp name_hint(_language, main),
    do: gettext("Empty uses the name in {$language}", language: Languages.name(main))

  defp characters(text) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} character}}\n* {{{$count} characters}}",
      count: String.length(text || "")
    )
  end
end
