# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.ProductDraft.Related do
  @moduledoc "The products a person picked to show beside this one, in the order buyers see them."

  use MishkaCommerceWeb.FieldTypes.ProductDraft

  alias MishkaCommerceWeb.{Components, Design}

  @impl true
  def render(assigns, _field) do
    assigns = assign(assigns, :related, Draft.held(assigns.state)["related"])

    ~H"""
    <div
      id={@id}
      tabindex="-1"
      data-heads-itself
      data-testid="commerce-editor-related"
      class="flex flex-col outline-none"
    >
      <div
        :for={{product, index} <- Enum.with_index(@related)}
        class="flex items-center gap-2.5 border-b border-[#f0efea] py-2 last:border-b-0"
        data-testid={"commerce-editor-beside-#{product["key"]}"}
      >
        <Components.swatch look={product["look"]} size={36} />
        <span class="min-w-0 flex-1">
          <bdi class="block text-[12.5px] leading-[1.4] font-bold text-[#17161a]">
            {product["name"]}
          </bdi>
          <span
            :if={product["status"] != "live"}
            class="block text-[11.5px] font-medium text-[#8a5a00]"
          >
            {gettext("{$state}, so buyers do not see it yet", state: state(product["status"]))}
          </span>
        </span>
        <.row_buttons
          list="related"
          key={product["key"]}
          id={@id}
          index={index}
          count={length(@related)}
          name={product["name"]}
          remove={gettext("Take {$product} off the list", product: product["name"])}
          myself={@myself}
        />
      </div>
      <p :if={@related == []} class="m-0 text-[11.5px] leading-[1.5] font-medium text-[#6f6d68]">
        {gettext("Nothing is picked yet, so the site shows nothing under this product.")}
      </p>
    </div>
    """
  end

  defp state(status), do: Design.entry(:product, String.to_existing_atom(status)).label
end
