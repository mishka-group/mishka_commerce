# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.ProductDraft.Photos do
  @moduledoc """
  The photos of a product, from the site's media library, in the order buyers see them. The first is the main one.

  Each has a description for who cannot see it, and may show one variant. The order changes by the buttons of a photo, so it
  works with a keyboard and under a thumb alike, and the button that was pressed keeps the focus.
  """

  use MishkaCommerceWeb.FieldTypes.ProductDraft

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.PhotoPicker

  @impl true
  def render(assigns, _field) do
    draft = Draft.held(assigns.state)

    assigns =
      assign(assigns,
        about: Held.about(assigns.state),
        photos: draft["photos"],
        variants: shown(draft)
      )

    ~H"""
    <div
      id={@id}
      tabindex="-1"
      data-heads-itself
      data-testid="commerce-editor-photos"
      class="flex flex-col gap-3 outline-none"
    >
      <ul
        :if={@photos != []}
        class="m-0 grid list-none grid-cols-[repeat(auto-fill,minmax(150px,1fr))] gap-3 p-0"
      >
        <li
          :for={{photo, index} <- Enum.with_index(@photos)}
          id={cell_id(@id, photo["key"]) <> "-tile"}
          class="flex min-w-0 flex-col gap-2 rounded-[14px] border border-[#ecebe6] bg-white p-2"
          data-testid={"commerce-editor-photo-#{photo["key"]}"}
        >
          <span class="relative block">
            <Components.swatch
              photo={photo["url"]}
              size={nil}
              class="aspect-square w-full rounded-[10px]!"
            />
            <span
              :if={index == 0}
              class="absolute start-1.5 top-1.5 rounded-[7px] bg-[#17161a] px-2 py-[3px] text-[10.5px] font-bold text-white"
            >
              {gettext("Main")}
            </span>
          </span>
          <span class="flex justify-between gap-1">
            <.small
              :if={index > 0}
              icon="star"
              label={gettext("Make photo {$at} the main one", at: index + 1)}
              op="move"
              list="photos"
              key={photo["key"]}
              way="first"
              myself={@myself}
              disabled={@disabled}
            />
            <span class="ms-auto">
              <.row_buttons
                list="photos"
                key={photo["key"]}
                id={@id}
                index={index}
                count={length(@photos)}
                name={gettext("photo")}
                remove={gettext("Take photo {$at} away", at: index + 1)}
                myself={@myself}
                flat
              />
            </span>
          </span>
          <UIAdapter.cell_input
            id={cell_id(@id, photo["key"])}
            name={input(@state, ["photos", photo["key"], "alt"])}
            value={photo["alt"]}
            label={gettext("What photo {$at} shows, for who cannot see it", at: index + 1)}
            placeholder={gettext("What it shows")}
            maxlength={250}
            wrong={wrong(assigns, photo["key"]) != []}
            described_by={cell_id(@id, photo["key"]) <> "-problem"}
            disabled={@disabled}
          />
          <span
            :if={@variants != []}
            class="relative block [&_select]:h-[34px]! [&_select]:text-[12px]! max-[640px]:[&_select]:h-11!"
          >
            <label for={cell_id(@id, photo["key"]) <> "-shows"} class="sr-only">
              {gettext("The variant photo {$at} shows", at: index + 1)}
            </label>
            <UIAdapter.select
              id={cell_id(@id, photo["key"]) <> "-shows"}
              name={input(@state, ["photos", photo["key"], "shows"])}
              value={photo["shows"]}
              options={@variants}
              prompt={gettext("Every variant")}
              disabled={@disabled}
            />
          </span>
          <UIAdapter.field_error
            errors={wrong(assigns, photo["key"])}
            id={cell_id(@id, photo["key"]) <> "-problem"}
          />
        </li>
      </ul>

      <.live_component
        :if={@about.site_id && !@disabled}
        module={PhotoPicker}
        id={@id <> "-picker"}
        add_id={@id <> "-add"}
        site_id={@about.site_id}
        current_user={@state.current_user}
        opened={@state.opened}
        empty?={@photos == []}
        target={@myself}
      />
    </div>
    """
  end

  defp shown(%{"variants" => [_only]}), do: []

  defp shown(%{"variants" => variants} = draft),
    do: Enum.map(variants, &{Draft.label(&1, draft), &1["key"]})
end
