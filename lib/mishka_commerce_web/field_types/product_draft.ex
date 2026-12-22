# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.ProductDraft do
  @moduledoc """
  What the boxes of the product editor share. Each is a field type that draws one part of the draft the form holds
  (`MishkaCommerceWeb.Parts.Catalogue.Editor.Draft`), whatever its own field is called:

  | Field type | Draws |
  |---|---|
  | `MishkaCommerceWeb.FieldTypes.ProductDraft.Words` | the name and the texts of each language |
  | `MishkaCommerceWeb.FieldTypes.ProductDraft.Listing` | the address and the words for search |
  | `MishkaCommerceWeb.FieldTypes.ProductDraft.Grid` | the options, and a row of boxes for each variant |
  | `MishkaCommerceWeb.FieldTypes.ProductDraft.Photos` | the photos in their order |
  | `MishkaCommerceWeb.FieldTypes.ProductDraft.Parts` | what a set is made of |
  | `MishkaCommerceWeb.FieldTypes.ProductDraft.Related` | the products beside it |

  Their inputs post under the form's `draft`, and a mistake is keyed by its cell: `"en.name"`, `"n2.price"`. A press is the
  form's event `"editor"` (`MishkaCommerceWeb.Parts.Catalogue.Editor.Events`).
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.UIAdapter

  @doc "The part of a field type every box of the draft has: it reads nothing from its own field, and errors by cell."
  defmacro __using__(_opts) do
    quote do
      @behaviour MishkaGervaz.Form.Behaviours.FieldType

      use Phoenix.Component
      use Gettext, backend: MishkaCmsCore.Gettext

      import MishkaCommerceWeb.FieldTypes.ProductDraft

      alias MishkaCommerceWeb.Parts.Catalogue.Editor.{Draft, Held}
      alias MishkaCommerceWeb.UIAdapter

      @impl true
      def parse_params(value, _config), do: value

      @impl true
      def sanitize(value, _config), do: value

      @impl true
      def default_ui, do: %{type: :product_draft}

      @impl true
      def key_errors?, do: true
    end
  end

  @doc "The name of an input of the draft: `form[draft][variants][n1][price]`."
  @spec input(map(), [String.t()]) :: String.t()
  def input(%{form: %{name: form}}, path), do: "#{form}[draft]" <> Enum.map_join(path, &"[#{&1}]")

  @doc "The id of the box of the cell `key` of the field `id`, as a link to a mistake knows it."
  @spec cell_id(String.t(), String.t()) :: String.t()
  def cell_id(id, key), do: "#{id}-#{String.replace(key, ".", "-")}"

  @doc "The sentences about the cell `key`, or under `nil` those about the whole box."
  @spec wrong(map(), String.t()) :: [String.t()]
  def wrong(%{key_errors: %{} = errors}, key), do: errors |> Map.get(key, []) |> List.wrap()
  def wrong(_no_errors, _key), do: []

  @doc "The errors of the rows `keys`, by the id each of its boxes is described by."
  @spec row_errors(map(), String.t(), [String.t()]) :: [String.t()]
  def row_errors(assigns, row, cells), do: Enum.flat_map(cells, &wrong(assigns, "#{row}.#{&1}"))

  attr(:list, :string, required: true)
  attr(:key, :string, required: true)
  attr(:id, :string, required: true, doc: "of the field; the buttons are `<id>-<key>-<way>`")
  attr(:index, :integer, required: true)
  attr(:count, :integer, required: true)
  attr(:name, :string, required: true, doc: "what is moved, for a screen reader")
  attr(:myself, :any, required: true)
  attr(:remove, :string, required: true)

  attr(:flat, :boolean,
    default: false,
    doc: "the rows stand beside each other, not under each other"
  )

  @doc "The buttons of a row of an ordered list: one place earlier, one later, and off the list."
  def row_buttons(assigns) do
    ~H"""
    <span class="flex flex-none items-center gap-1">
      <.small
        :if={@count > 1}
        id={"#{@id}-#{@key}-earlier"}
        icon={if @flat, do: "chevl", else: "chevu"}
        label={
          gettext("Move {$name} one place earlier, it is {$at} of {$count}",
            name: @name,
            at: @index + 1,
            count: @count
          )
        }
        disabled={@index == 0}
        myself={@myself}
        op="move"
        list={@list}
        key={@key}
        way="earlier"
      />
      <.small
        :if={@count > 1}
        id={"#{@id}-#{@key}-later"}
        icon={if @flat, do: "chevr", else: "chevd"}
        label={
          gettext("Move {$name} one place later, it is {$at} of {$count}",
            name: @name,
            at: @index + 1,
            count: @count
          )
        }
        disabled={@index == @count - 1}
        myself={@myself}
        op="move"
        list={@list}
        key={@key}
        way="later"
      />
      <.small
        id={"#{@id}-#{@key}-remove"}
        icon="x"
        label={@remove}
        myself={@myself}
        op="remove"
        list={@list}
        key={@key}
      />
    </span>
    """
  end

  attr(:id, :string, default: nil)
  attr(:icon, :string, required: true)
  attr(:label, :string, required: true)
  attr(:myself, :any, required: true)
  attr(:disabled, :boolean, default: false)
  attr(:op, :string, required: true)
  attr(:list, :string, default: nil)
  attr(:key, :string, default: nil)
  attr(:way, :string, default: nil)
  attr(:value, :string, default: nil)
  attr(:class, :any, default: nil)

  @doc "A small square button that changes a row of the draft."
  def small(assigns) do
    ~H"""
    <button
      type="button"
      id={@id}
      aria-label={@label}
      title={@label}
      disabled={@disabled}
      phx-click="editor"
      phx-target={@myself}
      phx-value-op={@op}
      phx-value-list={@list}
      phx-value-key={@key}
      phx-value-way={@way}
      phx-value-name={@value}
      class={[
        "grid size-7 flex-none cursor-pointer place-items-center rounded-[8px] border border-[#ecebe6] bg-white text-[#5c5a54] transition-colors hover:border-[#dcdad3] hover:bg-[#f7f6f3] disabled:cursor-not-allowed disabled:opacity-40 max-[640px]:size-11 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#5b57d6]",
        @class
      ]}
    >
      <UIAdapter.glyph
        name={@icon}
        size={12}
        stroke="2.2"
        class={@icon in ["chevl", "chevr"] && "rtl:-scale-x-100"}
      />
    </button>
    """
  end

  attr(:photo, :string, default: nil)
  attr(:class, :any, default: "size-9 rounded-[10px]")

  @doc "The photo of a row, or a quiet tile while it has none."
  def thumb(assigns) do
    ~H"""
    <img
      :if={@photo}
      src={at(@photo)}
      alt=""
      loading="lazy"
      class={["flex-none bg-[#f2f1ec] object-cover", @class]}
    />
    <span
      :if={!@photo}
      aria-hidden="true"
      class={["grid flex-none place-items-center bg-[#f2f1ec] text-[#8a877f]", @class]}
    >
      <UIAdapter.glyph name="box" size={15} />
    </span>
    """
  end

  @doc "The address of a file of the media library."
  @spec at(String.t()) :: String.t()
  def at("/" <> _rest = path), do: path
  def at("http" <> _rest = url), do: url
  def at(path), do: "/" <> path
end
