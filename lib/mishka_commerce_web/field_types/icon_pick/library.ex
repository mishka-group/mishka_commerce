# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.IconPick.Library do
  @moduledoc "The icons of `MishkaCommerceWeb.FieldTypes.IconPick`, with the text a person looks for in the library."

  use Phoenix.LiveComponent
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Catalogue.Looks
  alias MishkaCommerceWeb.UIAdapter
  alias Phoenix.LiveView.JS

  @impl true
  def mount(socket), do: {:ok, assign(socket, text: "", found: [])}

  @impl true
  def handle_event("find", %{"value" => typed}, socket) when is_binary(typed) do
    text = typed |> String.trim() |> String.slice(0, 40)

    {:noreply,
     assign(socket, text: text, found: if(text == "", do: [], else: Looks.find_icons(text)))}
  end

  def handle_event(_unknown, _params, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    assigns = assign(assigns, :icons, icons(assigns))

    ~H"""
    <div
      id={@id}
      tabindex="-1"
      class="flex flex-col gap-2.5 outline-none"
      data-testid="commerce-icon-pick"
    >
      <div class="flex flex-wrap gap-1.5" role="radiogroup" aria-label={gettext("Icon of the tile")}>
        <UIAdapter.icon_choice
          id={@id <> "-usual"}
          name={@name}
          value=""
          icon={@usual}
          label={gettext("Automatic: the icon of its kind")}
          words={gettext("Automatic")}
          checked={@value in [nil, ""]}
          disabled={@disabled}
        />
        <UIAdapter.icon_choice
          :for={icon <- @icons}
          id={"#{@id}-#{icon}"}
          name={@name}
          value={icon}
          icon={icon}
          label={spoken(icon)}
          checked={@value == icon}
          disabled={@disabled}
        />
      </div>
      <UIAdapter.cell_input
        id={@id <> "-find"}
        form={@id <> "-no-form"}
        value={@text}
        label={gettext("Find another icon by its English name")}
        placeholder={gettext("Find another icon, such as fire")}
        maxlength={40}
        disabled={@disabled}
        class="w-full max-w-[280px]"
        phx-keyup={JS.push("find", target: @myself)}
      />
      <p
        :if={@text != "" and @found == []}
        class="m-0 text-[11.5px] font-medium text-[#6f6d68]"
        role="status"
      >
        {gettext("No icon has that in its name.")}
      </p>
    </div>
    """
  end

  defp icons(%{value: value, found: found}) do
    chosen = if value in [nil, ""] or value in Looks.icons(), do: [], else: [value]
    Enum.uniq(Looks.icons() ++ chosen ++ found)
  end

  defp spoken("hero-" <> name), do: String.replace(name, "-", " ")
  defp spoken(name), do: name
end
