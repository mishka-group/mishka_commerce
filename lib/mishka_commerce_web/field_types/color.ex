# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.Color do
  @moduledoc """
  A colour in a gervaz form: the browser's own colour control, a box to type or paste six digits in, and the colours of the
  store's palette to press (`MishkaCommerce.Catalogue.Looks.palette/1`). "Automatic" takes the colour away.

      field :color, MishkaCommerceWeb.FieldTypes.Color

  The field is one text, `#8f9f7c`, or nothing. A text that is no colour stays in the box as it was typed, with a sentence under
  it. `control/1` is the same without a form's field, for a box of the product's draft, and `read/1` reads what it posts.

  A browser always sends a colour from its control, so the control posts beside what it was drawn with: only one that differs
  was picked. The colours of the palette are read the same way.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Catalogue.{Look, Looks}
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.Held
  alias MishkaCommerceWeb.UIAdapter

  @none "none"

  @impl true
  def render(assigns, _field) do
    chosen = Held.chosen(assigns.state)

    assigns =
      assign(assigns,
        typed: typed(assigns.value),
        palette: Looks.palette(chosen.site_id),
        shown: chosen.untouched
      )

    ~H"""
    <.control
      id={@id}
      name={@name}
      typed={@typed}
      shown={@shown}
      palette={@palette}
      label={gettext("Colour of the tile")}
      disabled={@disabled}
    />
    """
  end

  attr(:id, :string, required: true)
  attr(:name, :string, required: true)
  attr(:typed, :string, required: true, doc: "what is in the box")
  attr(:shown, :string, default: nil, doc: "the colour that is drawn while the box is empty")
  attr(:palette, :list, required: true)
  attr(:label, :string, required: true)
  attr(:wrong, :boolean, default: false)
  attr(:described_by, :string, default: nil)
  attr(:disabled, :boolean, default: false)

  @doc "The control, the box and the palette."
  @spec control(map()) :: Phoenix.LiveView.Rendered.t()
  def control(assigns) do
    held =
      case Look.color(assigns.typed) do
        {:ok, color} -> color
        :error -> nil
      end

    assigns = assign(assigns, held: held, drawn: held || assigns.shown || hd(assigns.palette))

    ~H"""
    <div class="flex flex-wrap items-center gap-2" role="group" aria-label={@label}>
      <UIAdapter.hidden_input name={@name <> "[drawn]"} value={@drawn} />
      <UIAdapter.hidden_input
        name={@name <> "[held]"}
        value={@held || (@typed == "" && none()) || ""}
      />
      <UIAdapter.color_input
        id={@id <> "-pick"}
        name={@name <> "[pick]"}
        value={@drawn}
        label={gettext("{$what}: pick one", what: @label)}
        disabled={@disabled}
      />
      <UIAdapter.cell_input
        id={@id}
        name={@name <> "[text]"}
        value={@typed}
        label={gettext("{$what}, such as #8f9f7c", what: @label)}
        placeholder={gettext("Automatic")}
        maxlength={9}
        digits
        wrong={@wrong}
        described_by={@described_by}
        disabled={@disabled}
        class="w-[104px]!"
      />
      <span class="flex flex-wrap items-center gap-[5px]">
        <UIAdapter.color_choice
          :for={color <- @palette}
          id={"#{@id}-#{String.trim_leading(color, "#")}"}
          name={@name <> "[choice]"}
          value={color}
          label={color}
          checked={color == @held}
          disabled={@disabled}
        />
        <UIAdapter.color_choice
          id={@id <> "-none"}
          name={@name <> "[choice]"}
          value={none()}
          label={gettext("Automatic")}
          checked={@typed == ""}
          disabled={@disabled}
        />
      </span>
    </div>
    """
  end

  defp none, do: @none

  @impl true
  def parse_params(value, _config) do
    typed = read(value)

    case Look.color(typed) do
      {:ok, color} -> color
      :error when typed == "" -> nil
      :error -> %{"typed" => typed, "problem" => sentence()}
    end
  end

  @impl true
  def validate(%{"problem" => sentence}, _config), do: {:error, sentence}
  def validate(value, _config), do: {:ok, value}

  @impl true
  def default_ui, do: %{type: :color}

  @doc "What to type."
  @spec sentence() :: String.t()
  def sentence, do: gettext("Type a colour as six digits, such as #8f9f7c.")

  @doc "What a person chose, of what `control/1` posted: a pressed colour, a picked one, or what is in the box."
  @spec read(term()) :: String.t()
  def read(%{"choice" => choice, "held" => held}) when is_binary(choice) and choice != held,
    do: if(choice == @none, do: "", else: choice)

  def read(%{"pick" => pick, "drawn" => drawn}) when is_binary(pick) and pick != drawn, do: pick

  def read(%{"text" => text}) when is_binary(text),
    do: text |> String.trim() |> String.slice(0, 20)

  def read(%{"typed" => typed}) when is_binary(typed), do: typed
  def read(text) when is_binary(text), do: text
  def read(_nothing), do: ""

  defp typed(%{"typed" => typed}), do: typed
  defp typed(value), do: read(value)
end
