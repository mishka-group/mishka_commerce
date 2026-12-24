# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Custom.FilePick do
  @moduledoc """
  The box of a custom field of the kind File: the address of a file in the media library of the site, a line that names it, and the
  core's chooser to take or upload a picture or a document.

  The address stays the form's own field. `select` is given the address of a pick and says what tells the form
  (`t:Phoenix.LiveView.JS.t/0`).
  """

  use Phoenix.LiveComponent
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCoreWeb.Live.Admin.Components.ContentMediaChooser
  alias MishkaCommerceWeb.UIAdapter

  @accepts %{"images" => :images, "documents" => :documents}

  @impl true
  def mount(socket), do: {:ok, assign(socket, open: nil, url: nil, picks: 0)}

  @impl true
  def update(%{media: %{url: "" <> url}}, %{assigns: %{picks: picks}} = socket),
    do: {:ok, assign(socket, url: url, picks: picks + 1, open: nil)}

  def update(%{media: _closed}, socket), do: {:ok, socket}

  def update(assigns, socket) do
    new_socket = socket |> afresh(assigns) |> assign(assigns)
    {:ok, new_socket}
  end

  defp afresh(%{assigns: %{opened: before}} = socket, %{opened: opened}) when before != opened,
    do: assign(socket, :url, nil)

  defp afresh(socket, _assigns), do: socket

  @impl true
  def handle_event("library", %{"of" => of}, %{assigns: %{open: open}} = socket) do
    wanted = @accepts[of]
    {:noreply, assign(socket, :open, if(wanted != open, do: wanted))}
  end

  def handle_event(_unknown, _params, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <div id={@id} class="flex min-w-0 flex-col gap-2" data-role="commerce-file-pick">
      <UIAdapter.text_input
        id={@input_id}
        name={@name}
        value={(@file && @file.href) || @value}
        placeholder={gettext("The address of a file in the media library")}
        dir="ltr"
        disabled={@disabled}
        phx_debounce={300}
      />
      <span :if={@file} class="text-[11.5px] font-medium text-[#6f6d68]">
        <bdi>{@file.name}</bdi>
      </span>
      <div :if={!@disabled} class="flex flex-wrap gap-2">
        <UIAdapter.button
          :for={{of, words} <- [images: gettext("Pictures"), documents: gettext("Documents")]}
          look={:plain}
          type="button"
          id={"#{@id}-#{of}"}
          label={words}
          rest={%{"aria-expanded" => to_string(@open == of)}}
          phx-click="library"
          phx-value-of={of}
          phx-target={@myself}
        />
      </div>
      <div :if={@open} class="rounded-[14px] border border-[#ecebe6] bg-white p-3.5">
        <.live_component
          module={ContentMediaChooser}
          id={"#{@id}-library-#{@open}"}
          target={@id}
          notify={__MODULE__}
          site_id={@site_id}
          current_user={@current_user}
          accepts={@open}
          folder={gettext("Custom fields")}
          library={:open}
          back={false}
          in_form={true}
          opened={@opened}
        />
      </div>
      <span :if={@url} id={"#{@id}-pick-#{@picks}"} hidden phx-mounted={@select.(@url)}></span>
    </div>
    """
  end
end
