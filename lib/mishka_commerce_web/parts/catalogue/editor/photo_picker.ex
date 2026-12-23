# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.Editor.PhotoPicker do
  @moduledoc """
  "Add a photo" of the product editor: the core's chooser of the site's media library, to pick a picture or upload one. It
  stays open for the next pick until it is closed.

  A pick reaches the form as its event `"editor"` with `photo_add`, which looks the picture up in the site's own library.
  With a `value`, the params of another `op`, it is that one, the button is a small one and one pick closes it: the picture
  of an option's value.
  """

  use Phoenix.LiveComponent
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCoreWeb.Live.Admin.Components.ContentMediaChooser
  alias MishkaCommerceWeb.UIAdapter
  alias Phoenix.LiveView.JS

  @impl true
  def mount(socket), do: {:ok, assign(socket, open?: false, url: nil, picks: 0, value: nil)}

  @impl true
  def update(%{media: %{url: url}}, %{assigns: %{picks: picks}} = socket),
    do: {:ok, assign(socket, url: url, picks: picks + 1, open?: is_nil(socket.assigns.value))}

  def update(%{media: _closed}, socket), do: {:ok, socket}
  def update(assigns, socket), do: {:ok, assign(socket, assigns)}

  @impl true
  def handle_event("toggle", _params, socket), do: {:noreply, update(socket, :open?, &(not &1))}
  def handle_event(_unknown, _params, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <div id={@id} class={["flex min-w-0 flex-col gap-3", @open? && "basis-full"]}>
      <UIAdapter.button
        :if={@value}
        look={:plain}
        type="button"
        id={@add_id}
        label={(@open? && gettext("Close the library")) || @say}
        rest={%{"aria-expanded" => to_string(@open?)}}
        phx-click="toggle"
        phx-target={@myself}
      />
      <button
        :if={!@value}
        type="button"
        id={@add_id}
        aria-expanded={to_string(@open?)}
        phx-click="toggle"
        phx-target={@myself}
        data-testid="commerce-editor-photo-add"
        class={[
          "inline-flex min-h-11 cursor-pointer items-center justify-center gap-2 rounded-[12px] border border-dashed border-[#cfccc4] bg-[#faf9f6] px-4 text-[12.5px] font-bold text-[#4f4bcc] hover:bg-[#f2f1fc] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#5b57d6]",
          (@empty? and !@open?) && "min-h-[104px]"
        ]}
      >
        <UIAdapter.glyph name={if @open?, do: "check", else: "upload"} size={16} />
        {if @open?, do: gettext("Done with photos"), else: gettext("Add a photo")}
      </button>
      <div
        :if={@open?}
        class="rounded-[14px] border border-[#ecebe6] bg-white p-3.5"
        data-testid="commerce-editor-photo-library"
      >
        <.live_component
          module={ContentMediaChooser}
          id={@id <> "-library"}
          target={@id}
          notify={__MODULE__}
          site_id={@site_id}
          current_user={@current_user}
          accepts={:images}
          folder={gettext("Products")}
          library={:open}
          back={false}
          in_form={true}
          opened={@opened}
        />
      </div>
      <span
        :if={@url}
        id={"#{@id}-pick-#{@picks}"}
        hidden
        phx-mounted={
          JS.push("editor", value: Map.put(@value || %{op: "photo_add"}, :url, @url), target: @target)
        }
      ></span>
    </div>
    """
  end
end
