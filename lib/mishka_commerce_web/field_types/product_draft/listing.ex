# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.ProductDraft.Listing do
  @moduledoc """
  How the product stands in a search engine and which address it has, in the language that is open: a look at the listing, the
  page title, the address and the short description.

  An address left empty is made from the name in its own script when the product is saved, and one that is saved stays as it is
  until somebody changes it. Links to an address that buyers have seen lead on to the new one.
  """

  use MishkaCommerceWeb.FieldTypes.ProductDraft

  alias MishkaCommerceWeb.UIAdapter.Pieces

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerceWeb.FieldTypes.ProductDraft.Words

  @shown 155

  @impl true
  def render(assigns, _field) do
    about = Held.about(assigns.state)

    assigns =
      assign(assigns,
        about: about,
        main: List.first(about.languages),
        texts: Draft.held(assigns.state)["texts"],
        product: Held.product(assigns.state)
      )

    ~H"""
    <div
      id={@id}
      tabindex="-1"
      data-heads-itself
      data-testid="commerce-editor-listing"
      class="outline-none"
    >
      <div
        :for={language <- @about.languages}
        :if={words = @texts[language]}
        data-language={language}
        hidden={language != @about.language}
        class={language == @about.language && "flex flex-col gap-3.5"}
      >
        <div
          class="min-w-0 rounded-[12px] border border-[#ecebe6] bg-white px-3.5 py-3"
          data-testid="commerce-editor-listing-preview"
        >
          <div class={["truncate text-[11px] text-[#177a53]", Pieces.mono_font()]} dir="ltr">
            {address(words, @about)}
          </div>
          <div
            class="mt-1 truncate text-[14px] font-bold text-[#3b47b8]"
            dir={Languages.direction(language)}
          >
            {title(words, @texts[@main], @about)}
          </div>
          <div
            class="mt-0.5 line-clamp-2 text-[12px] leading-[1.45] font-medium text-[#5c5a54]"
            dir={Languages.direction(language)}
          >
            {short(words, @texts[@main])}
          </div>
        </div>
        <Words.box
          assigns={assigns}
          language={language}
          word="seo_title"
          words={words}
          label={gettext("Page title")}
          placeholder={title(words, @texts[@main], @about)}
          description={of(words["seo_title"], 60)}
        />
        <div class="flex flex-col gap-1.5">
          <Words.box
            assigns={assigns}
            language={language}
            word="slug"
            words={words}
            label={gettext("Address")}
            prefix="/products/"
            placeholder={gettext("made from the name")}
            description={note(words, language, saved(@product, language))}
          />
          <button
            :if={not Draft.blank?(words["slug"]) and not Draft.blank?(words["name"])}
            type="button"
            phx-click="editor"
            phx-target={@myself}
            phx-value-op="follow_name"
            phx-value-language={language}
            data-testid="commerce-editor-follow-name"
            class="cursor-pointer self-start border-0 bg-transparent p-0 text-[11.5px] font-bold text-[#4f4bcc] hover:underline max-[640px]:min-h-11 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#5b57d6]"
          >
            {gettext("Follow the name again")}
          </button>
        </div>
        <Words.box
          assigns={assigns}
          language={language}
          word="seo_description"
          words={words}
          label={gettext("Short description")}
          rows={3}
          placeholder={gettext("Empty uses the start of the description")}
          description={of(words["seo_description"], 160)}
        />
      </div>
    </div>
    """
  end

  defp address(words, about) do
    slug = if Draft.blank?(words["slug"]), do: "…", else: words["slug"]
    "#{about[:host]}/products/#{slug}"
  end

  defp title(words, main, about) do
    first([words["seo_title"], words["name"], main["name"]]) ||
      gettext("Name of the product, {$store}", store: about[:store] || "")
  end

  defp short(words, main) do
    case first([words["seo_description"], words["description"], main["description"]]) do
      nil -> gettext("The start of the description shows here.")
      text -> String.slice(text, 0, @shown)
    end
  end

  defp first(texts), do: Enum.find(texts, &(not Draft.blank?(&1)))

  defp of(text, most) do
    gettext("{$count} of {$most}", count: String.length(text || ""), most: most)
  end

  defp saved(nil, _language), do: nil

  defp saved(%{texts: texts, published_at: published_at}, language) do
    text = Enum.find(texts, &(&1.language == language))
    text && %{slug: text.slug, seen?: not is_nil(published_at)}
  end

  defp note(%{"slug" => slug}, _language, %{slug: slug}), do: nil

  defp note(_words, _language, %{slug: old, seen?: true}) when is_binary(old),
    do: gettext("The old address, {$address}, will lead to the new one.", address: old)

  defp note(%{"slug" => ""}, language, _saved) do
    gettext("It follows the name in {$language} and keeps its script.",
      language: Languages.name(language)
    )
  end

  defp note(_words, _language, _saved), do: nil
end
