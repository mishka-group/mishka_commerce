# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Custom.FieldCells do
  @moduledoc "The cells of the custom fields on their page (`MishkaCommerce.Custom.Fragments.FieldScreen`)."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Custom.FieldWords

  @new_for 86_400

  @doc "The name with what is special about it, and the key."
  @spec name(map()) :: Phoenix.LiveView.Rendered.t()
  def name(field) do
    assigns = %{__changed__: nil, field: field, new?: new?(field)}

    ~H"""
    <span class="block min-w-0">
      <span class="flex flex-wrap items-center gap-1.5">
        <bdi class="text-[13px] font-bold [overflow-wrap:anywhere] text-[#17161a]">{@field.name}</bdi>
        <span
          :if={@field.needed}
          title={gettext("A record cannot be saved without a value")}
          class="rounded-md border border-[#f1dfae] bg-[#fdf3dc] px-1.5 py-px text-[10px] font-bold text-[#8a5a00]"
        >
          {gettext("Needed")}
        </span>
        <span
          :if={@new?}
          class="rounded-md border border-[#cfe9dc] bg-[#e9f6ef] px-1.5 py-px text-[10px] font-bold text-[#177a53]"
        >
          {gettext("New")}
        </span>
        <span
          :if={@field.erase_at}
          class="rounded-md border border-[#f3cfd6] bg-[#fdf0f2] px-1.5 py-px text-[10px] font-bold text-[#a23a52]"
        >
          {gettext("Being deleted")}
        </span>
      </span>
      <bdi
        dir="ltr"
        class={[
          "mt-0.5 block text-[11px] [overflow-wrap:anywhere] text-[#6f6d68]",
          Components.mono_font()
        ]}
      >{@field.key}</bdi>
    </span>
    """
  end

  defp new?(%{archived_at: nil, inserted_at: at}),
    do: DateTime.diff(DateTime.utc_now(), at) < @new_for

  defp new?(_away), do: false

  @doc "The kind with its icon, and the choices of one that has them."
  @spec kind(map()) :: Phoenix.LiveView.Rendered.t()
  def kind(field) do
    kind = FieldWords.kind(field)

    assigns = %{
      __changed__: nil,
      icon: (kind && kind.icon) || "puzzle",
      label: (kind && kind.label) || gettext("Its plugin is off"),
      choices: if(field.choices != [], do: Localized.list(field.choices))
    }

    ~H"""
    <span class="flex min-w-0 items-center gap-2">
      <Components.tile icon={@icon} tone={:mute} size={26} />
      <span class="min-w-0">
        <span class="block text-xs font-bold text-[#3a382f]">{@label}</span>
        <bdi
          :if={@choices}
          title={@choices}
          class="block truncate text-[10.5px] font-medium text-[#6f6d68]"
        >{@choices}</bdi>
      </span>
    </span>
    """
  end

  @doc "Where it shows."
  @spec places(map()) :: Phoenix.LiveView.Rendered.t()
  def places(%{places: places, record: record}) do
    assigns = %{__changed__: nil, places: Enum.map(places, &FieldWords.place(&1, record))}

    ~H"""
    <span class="flex min-w-0 flex-wrap gap-[5px]">
      <Components.chip :for={place <- @places}>{place}</Components.chip>
    </span>
    """
  end

  @doc "Whether the store or a plugin brought it: the kind of a plugin leaves with the plugin."
  @spec added_by(map()) :: Phoenix.LiveView.Rendered.t()
  def added_by(field) do
    kind = FieldWords.kind(field)
    assigns = %{__changed__: nil, plugin: kind && kind.plugin && kind.label}

    ~H"""
    <span :if={!@plugin} class="text-xs font-semibold text-[#3a382f]">{gettext("This store")}</span>
    <Components.chip :if={@plugin} plugin>{@plugin}</Components.chip>
    """
  end

  @doc "The languages its values are said in."
  @spec languages(map()) :: Phoenix.LiveView.Rendered.t()
  def languages(%{translated: translated?, site_id: site_id}) do
    said =
      if translated?,
        do: site_id |> Languages.site() |> Enum.map(&Languages.name/1) |> Localized.list(),
        else: gettext("Same in every language")

    assigns = %{__changed__: nil, said: said, translated?: translated?}

    ~H"""
    <span class={[
      "text-xs font-semibold [overflow-wrap:anywhere]",
      if(@translated?, do: "text-[#17161a]", else: "text-[#6f6d68]")
    ]}>
      {@said}
    </span>
    """
  end

  @doc "How many records have a value in it."
  @spec filled(map()) :: Phoenix.LiveView.Rendered.t()
  def filled(%{filled: %{has: has, of: all}, needed: needed?}) do
    empty = max(all - has, 0)

    assigns = %{
      __changed__: nil,
      has: has,
      all: max(all, 1),
      said: gettext("{$has} of {$all}", has: Localized.number(has), all: Localized.number(all)),
      missing: if(needed? and empty > 0, do: gettext("{$count} still empty", count: empty))
    }

    ~H"""
    <span class="block min-w-0">
      <span class={["block text-[13px] font-semibold text-[#17161a]", Components.space_font()]}>
        {@said}
      </span>
      <Components.meter
        value={@has}
        max={@all}
        label={gettext("With a value")}
        shown={@said}
        tone={if @missing, do: :warn, else: :info}
        class="mt-1 h-1 w-full"
      />
      <span :if={@missing} class="mt-[3px] block text-[10.5px] font-medium text-[#8a5a00]">
        {@missing}
      </span>
    </span>
    """
  end

  @doc "The look of a button of a row: its icon alone, with its words for a screen reader and as its title."
  @spec icon_button() :: String.t()
  def icon_button, do: Components.button_class(:icon) <> " [&_.lbl]:sr-only"

  ## What the table reads

  @doc "The fields of one kind of record."
  @spec of_record(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def of_record(query, record, _state), do: Ash.Query.filter(query, record == ^record)

  @doc "The fields that are in use, or those that were put away."
  @spec away(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def away(query, true, _state), do: Ash.Query.filter(query, not is_nil(archived_at))
  def away(query, _in_use, _state), do: Ash.Query.filter(query, is_nil(archived_at))

  @doc "Whether the field is in use."
  @spec here?(map(), map()) :: boolean()
  def here?(field, _state), do: is_nil(field.archived_at)

  @doc "Whether the field is in use and is no part of a record type."
  @spec own?(map(), map()) :: boolean()
  def own?(field, state), do: here?(field, state) and is_nil(field.type_id)

  @doc "Whether the field was put away and can come back."
  @spec back?(map(), map()) :: boolean()
  def back?(field, _state), do: not is_nil(field.archived_at) and is_nil(field.erase_at)

  @doc "Whether the field was put away and can be deleted for good."
  @spec erasable?(map(), map()) :: boolean()
  def erasable?(field, state), do: back?(field, state) and is_nil(field.type_id)

  @doc "The line under the words of an empty list."
  @spec empty() :: String.t()
  def empty,
    do: gettext("Add the first one: it shows at once in the form, and wherever you put it.")
end
