# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.CustomFields do
  @moduledoc """
  What a record has in the custom fields of its store (`MishkaCommerce.Custom.Field`), one control for each, by its kind. The value
  is the record's `custom`, and the action checks every value again (`MishkaCommerce.Custom.Changes.KeepFields`).

      field :custom, MishkaCommerceWeb.FieldTypes.CustomFields do
        options &CustomFields.of_collection/1
        visible &CustomFields.of_collection?/1
      end

  A form shows the fields that are put in the editor, and one that needs a value wherever it is put. A field the form does not show
  keeps what it has, since a save goes over what the record held.

  A switch nobody touched stays unanswered: "No" is kept once somebody turned it off, or where the store asks for an answer.

  `boxes/1` draws them outside a field, such as for each variant in the grid of the product editor.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Custom.{Field, Fields, Kinds}
  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerceWeb.FieldTypes.{Money, Options}
  alias MishkaCommerceWeb.Parts.Custom.FilePick
  alias MishkaCommerceWeb.UIAdapter
  alias Phoenix.LiveView.JS

  @typedoc "A field as a form asks for it."
  @type entry :: %{field: Field.t(), input: map(), held: term()}

  @doc "The fields a form of a product asks for."
  @spec of_product(map()) :: [entry()]
  def of_product(state), do: entries(state, :product)

  @doc "Whether a form of a product asks for one."
  @spec of_product?(map()) :: boolean()
  def of_product?(state), do: of_product(state) != []

  @doc "The fields a form of a collection asks for."
  @spec of_collection(map()) :: [entry()]
  def of_collection(state), do: entries(state, :collection)

  @doc "Whether a form of a collection asks for one."
  @spec of_collection?(map()) :: boolean()
  def of_collection?(state), do: of_collection(state) != []

  @doc "The fields the form of `state` asks for, of the kind of record its page handed as `record:` in the defaults."
  @spec of_page(map()) :: [entry()]
  def of_page(%{defaults: %{record: record}} = state), do: entries(state, record)
  def of_page(_state), do: []

  defp entries(state, record) do
    held = kept(state)
    for entry <- known(state, record), do: %{entry | held: held[entry.field.key]}
  end

  defp known(%{defaults: %{about: %{custom: custom}}}, record), do: custom[record] || []
  defp known(state, record), do: asked(record, store(state))

  @doc "The fields a form of a `record` of the store asks for, with nothing in them."
  @spec asked(atom(), String.t() | nil) :: [entry()]
  def asked(_record, nil), do: []

  def asked(record, site_id) do
    language = Gettext.get_locale(MishkaCmsCore.Gettext)

    for field <- Fields.of(record, site_id), :editor in field.places or field.needed do
      %{field: field, input: Kinds.input(field, site_id, language), held: nil}
    end
  end

  defp store(%{form: %{data: %{site_id: "" <> site_id}}}), do: site_id
  defp store(%{defaults: %{about: %{site_id: site_id}}}), do: site_id
  defp store(state), do: FormStore.store(state)

  defp kept(%{form: %{data: %{custom: %{} = custom}}}), do: custom
  defp kept(%{defaults: %{custom: %{} = custom}}), do: custom
  defp kept(_new), do: %{}

  @impl true
  def render(assigns, field) do
    entries = Options.read(field, assigns.state)
    given = if is_map(assigns.value), do: assigns.value, else: %{}
    held = Map.new(entries, &{&1.field.key, Map.get(given, &1.field.key, &1.held)})
    target = assigns[:myself]

    assigns =
      assign(assigns,
        entries: entries,
        held: held,
        site_id: store(assigns.state),
        pick: fn key ->
          &JS.push("combobox_select",
            value: %{field: field.name, value: Map.put(held, key, &1)},
            target: target
          )
        end
      )

    ~H"""
    <.boxes
      id={@id}
      name={@name}
      entries={@entries}
      held={@held}
      site_id={@site_id}
      user={@state.current_user}
      opened={@state.opened}
      pick={@pick}
      disabled={@disabled}
    />
    """
  end

  attr(:id, :string, required: true)
  attr(:name, :string, required: true, doc: "what the boxes post under")
  attr(:entries, :list, required: true, doc: "`asked/2`")
  attr(:held, :map, required: true, doc: "the values by key, typed or kept")
  attr(:site_id, :string, default: nil)
  attr(:user, :any, required: true)
  attr(:opened, :any, default: 0)
  attr(:pick, :any, required: true, doc: "gives, for a key, what a pick of a file runs")
  attr(:disabled, :boolean, default: false)

  @doc "The controls, two in a row and one on a phone."
  def boxes(assigns) do
    files = files(assigns.entries, assigns.held, assigns.site_id)
    language = Gettext.get_locale(MishkaCmsCore.Gettext)

    rows =
      for %{field: field, input: input} <- assigns.entries do
        %{
          key: field.key,
          id: "#{assigns.id}-#{String.replace(field.key, ".", "-")}",
          input: input,
          posted: "#{assigns.name}[#{field.key}]",
          label: Field.name(field, language),
          needed: field.needed,
          value: assigns.held[field.key],
          file: files[field.key]
        }
      end

    assigns = assign(assigns, :rows, rows)

    ~H"""
    <div
      id={@id}
      role="group"
      data-heads-itself
      data-role="commerce-custom-fields"
      class="grid grid-cols-1 gap-x-4 gap-y-[15px] sm:grid-cols-2"
    >
      <div
        :for={row <- @rows}
        data-key={row.key}
        class={["min-w-0", row.input.as in [:words, :file, :switch] && "sm:col-span-full"]}
      >
        <UIAdapter.toggle_input
          :if={row.input.as == :switch}
          id={row.id}
          name={row.posted}
          label={row.label}
          checked={row.value in [true, "true"]}
          disabled={@disabled}
        />
        <UIAdapter.field_wrapper
          :if={row.input.as != :switch}
          for={row.id}
          label={row.label}
          required={row.needed}
        >
          <.box row={row} all={assigns} />
        </UIAdapter.field_wrapper>
      </div>
    </div>
    """
  end

  defp box(%{row: %{input: %{as: :words}}} = assigns) do
    words =
      case assigns.row.value do
        %{} = words -> words
        "" <> said -> %{hd(assigns.row.input.languages) => said}
        _none -> %{}
      end

    assigns = assign(assigns, :words, words)

    ~H"""
    <div class="flex flex-col gap-2">
      <div
        :for={{language, index} <- Enum.with_index(@row.input.languages)}
        class="flex items-center gap-2"
      >
        <span
          :if={match?([_main, _another | _more], @row.input.languages)}
          class="w-[92px] flex-none truncate text-[11.5px] font-semibold text-[#6f6d68]"
        >
          {Languages.name(language)}
        </span>
        <span class="min-w-0 flex-1" lang={language}>
          <UIAdapter.text_input
            id={if index == 0, do: @row.id, else: "#{@row.id}-#{language}"}
            name={"#{@row.posted}[#{language}]"}
            value={@words[language]}
            maxlength={@row.input.max}
            dir="auto"
            disabled={@all.disabled}
            phx_debounce={300}
          />
        </span>
      </div>
    </div>
    """
  end

  defp box(%{row: %{input: %{as: :choice}}} = assigns) do
    ~H"""
    <UIAdapter.select
      id={@row.id}
      name={@row.posted}
      value={to_string(@row.value)}
      options={with_kept(@row.input.choices, @row.value)}
      prompt={gettext("Not set")}
      disabled={@all.disabled}
    />
    """
  end

  defp box(%{row: %{input: %{as: :date}}} = assigns) do
    ~H"""
    <UIAdapter.date_input
      id={@row.id}
      name={@row.posted}
      value={to_string(@row.value)}
      disabled={@all.disabled}
    />
    """
  end

  defp box(%{row: %{input: %{as: :amount}}} = assigns) do
    ~H"""
    <UIAdapter.money_input
      id={@row.id}
      name={@row.posted}
      value={Money.text(@row.value, @row.input.currency)}
      currency={@row.input.currency}
      placeholder={nil}
      disabled={@all.disabled}
      required={@row.needed}
      phx_debounce={300}
    />
    """
  end

  defp box(%{row: %{input: %{as: :file}}} = assigns) do
    ~H"""
    <.live_component
      module={FilePick}
      id={@row.id <> "-pick"}
      input_id={@row.id}
      name={@row.posted}
      value={@row.value}
      file={@row.file}
      site_id={@all.site_id}
      current_user={@all.user}
      opened={@all.opened}
      disabled={@all.disabled}
      select={@all.pick.(@row.key)}
    />
    """
  end

  defp box(assigns) do
    ~H"""
    <span class={["flex items-center gap-2", @row.input.as == :text && "[&>div]:grow"]}>
      <UIAdapter.text_input
        id={@row.id}
        name={@row.posted}
        value={to_string(@row.value)}
        placeholder={@row.input[:placeholder]}
        inputmode={if @row.input.as == :number, do: "decimal"}
        maxlength={@row.input.as == :text && @row.input[:max]}
        dir="auto"
        disabled={@all.disabled}
        phx_debounce={300}
      />
      <span :if={@row.input[:unit]} class="flex-none text-xs font-semibold text-[#6f6d68]">
        {@row.input.unit}
      </span>
    </span>
    """
  end

  defp with_kept(choices, value) when value in [nil, ""], do: choices

  defp with_kept(choices, value) do
    if List.keymember?(choices, value, 1),
      do: choices,
      else: choices ++ [{gettext("{$choice}, no longer offered", choice: value), value}]
  end

  defp files(entries, held, site_id) do
    fields = for %{field: %{kind: "file"} = field} <- entries, do: field

    ids =
      for %{key: key} <- fields,
          {:ok, id} <- [Ecto.UUID.cast(held[key])],
          into: %{},
          do: {key, id}

    names = if ids == %{}, do: %{}, else: Fields.names([%{custom: ids}], fields, site_id)
    Map.new(ids, fn {key, id} -> {key, names[id]} end)
  end

  @impl true
  def parse_params(%{} = posted, %{options: entries}), do: typed(posted, entries)
  def parse_params(_nothing, _config), do: %{}

  @doc "What was posted for these fields, without the switches nobody touched and what is no field of the form."
  @spec typed(map(), [entry()]) :: map()
  def typed(posted, entries) do
    for %{field: %{key: key} = field, held: held} <- entries,
        {:ok, value} <- [Map.fetch(posted, key)],
        not untouched?(field, held, value),
        into: %{},
        do: {key, value}
  end

  defp untouched?(%{kind: "yes_no", needed: false}, nil, off) when off in ["false", false],
    do: true

  defp untouched?(_field, _held, _value), do: false

  @impl true
  def validate(value, _config), do: {:ok, value}

  @impl true
  def default_ui, do: %{type: :custom_fields}
end
