# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.ProductDraft.Parts do
  @moduledoc """
  What a set is made of: a row for each part with its units in one set, what they cost together and how many of the part can be
  sold. Taking the last part out makes it an ordinary product again.
  """

  use MishkaCommerceWeb.FieldTypes.ProductDraft

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.UIAdapter.Pieces

  alias MishkaCommerceWeb.Parts.Catalogue.Editor.SetWords

  @impl true
  def render(assigns, _field) do
    assigns =
      assign(assigns,
        parts: Draft.held(assigns.state)["parts"],
        currency: Held.about(assigns.state).currency
      )

    ~H"""
    <div
      id={@id}
      tabindex="-1"
      data-heads-itself
      data-testid="commerce-editor-parts"
      class="flex flex-col outline-none"
    >
      <div
        :for={{part, index} <- Enum.with_index(@parts)}
        class="flex flex-wrap items-center gap-2.5 border-b border-[#f0efea] py-2 last:border-b-0"
        data-testid={"commerce-editor-part-#{part["key"]}"}
      >
        <UIAdapter.cell_input
          id={cell_id(@id, part["key"])}
          name={input(@state, ["parts", part["key"], "quantity"])}
          value={part["quantity"]}
          label={gettext("Units of {$part} in one set", part: part["name"])}
          digits
          mode="numeric"
          maxlength={3}
          wrong={wrong(assigns, part["key"]) != []}
          described_by={cell_id(@id, part["key"]) <> "-problem"}
          disabled={@disabled}
          class="w-[52px]! text-center"
        />
        <Components.swatch look={part["look"]} size={36} />
        <span class="min-w-0 flex-[1_1_140px]">
          <bdi class="block text-[12.5px] leading-[1.4] font-bold text-[#17161a]">{part["name"]}</bdi>
          <span class="block text-[11.5px] font-medium text-[#6f6d68]">
            {SetWords.left(part)}
          </span>
        </span>
        <span class={["text-[12.5px] font-bold text-[#17161a]", Pieces.mono_font()]}>
          {SetWords.together(part, @currency)}
        </span>
        <.row_buttons
          list="parts"
          key={part["key"]}
          id={@id}
          index={index}
          count={length(@parts)}
          name={part["name"]}
          remove={gettext("Take {$part} out of the set", part: part["name"])}
          myself={@myself}
        />
        <UIAdapter.field_error
          errors={wrong(assigns, part["key"])}
          id={cell_id(@id, part["key"]) <> "-problem"}
          class="basis-full"
        />
      </div>
    </div>
    """
  end
end
