# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.ProductDraft.Grid do
  @moduledoc """
  The options of a product and its variants, up to twenty-four in one grid.

  A product with no option is one variant, drawn as plain fields with the price first. Each option has its values as chips;
  Enter in "New value", or leaving the box, adds what was typed, more than one parted by commas. "Set for every variant" writes
  one amount into all of them.

  The stock of a variant is typed once, while the variant is new. After that it changes on the Stock page, where each change is
  written down, and here it is only shown.

  "Colours and pictures" of an option gives each value its look, and another name: a value keeps its variants, their stock
  and its look as it is renamed. Each chip and each variant shows what it looks like now, before a save.

  In another language of the store each option has a box for its name and one for each value: what buyers of that language read. The
  language is the one picked above the texts.

  On a narrow page each variant is a card with the names of its boxes in it.

  The columns follow the reader: no cost for who may not know it, no shelf for what has none.
  """

  use MishkaCommerceWeb.FieldTypes.ProductDraft

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{Content, Look, Looks}
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.FieldTypes.{Color, CustomFields, StructFields}
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.PhotoPicker
  alias MishkaCommerceWeb.UIAdapter.Pieces
  alias Phoenix.LiveView.JS

  @cells ~w(sku price before cost stock grams)

  @impl true
  def render(assigns, _field) do
    draft = Draft.held(assigns.state)
    about = Held.about(assigns.state)

    assigns =
      assign(assigns,
        draft: draft,
        about: about,
        options: draft["options"],
        variants: draft["variants"],
        one?: Draft.live(draft["options"]) == [],
        cost?: Enum.any?(draft["variants"], &(&1["cost"] != nil)),
        goods?: Held.kind(assigns.state) == MishkaCommerce.Catalogue.Kinds.physical(),
        shelf: shelf(assigns.state),
        apply: "#{assigns.state.static.id}-apply",
        facts: Draft.facts(draft, Held.chosen(assigns.state)),
        palette: Looks.palette(about.site_id)
      )

    ~H"""
    <div
      id={@id}
      tabindex="-1"
      data-heads-itself
      data-testid="commerce-editor-variants"
      class="flex flex-col gap-3 outline-none @container"
    >
      <.one :for={variant <- @variants} :if={@one?} {row(assigns, variant)} />

      <div
        :for={option <- @options}
        class="flex flex-wrap items-start gap-x-3.5 gap-y-2.5 rounded-[12px] border border-[#ecebe6] bg-[#faf9f6] px-3.5 py-3"
        data-testid={"commerce-editor-option-#{option["key"]}"}
      >
        <div class="w-[150px] max-[640px]:w-full">
          <UIAdapter.field_wrapper for={cell_id(@id, option["key"])} label={gettext("Option")}>
            <UIAdapter.cell_input
              id={cell_id(@id, option["key"])}
              name={input(@state, ["options", option["key"], "name"])}
              value={option["name"]}
              label={gettext("Name of the option")}
              placeholder={gettext("Size, colour…")}
              maxlength={40}
              wrong={wrong(assigns, option["key"]) != []}
              described_by={cell_id(@id, option["key"]) <> "-problem"}
              disabled={@disabled}
            />
          </UIAdapter.field_wrapper>
        </div>
        <div class="min-w-0 flex-[1_1_260px]">
          <span class="mb-[5px] block text-xs leading-[1.45] font-bold text-[#3a382f]">
            {gettext("Values")}
          </span>
          <div class="flex flex-wrap items-center gap-[7px]">
            <span
              :for={value <- option["values"]}
              class="inline-flex h-[34px] items-center gap-1.5 rounded-[9px] border border-[#ecebe6] bg-white ps-2.5 pe-1 text-[12px] font-semibold text-[#3a382f] max-[640px]:h-11"
            >
              <Components.swatch
                :for={look <- [Look.of(drop_photos(@facts), nil, %{option["key"] => value})]}
                :if={look.from in ["option", "swatch"]}
                look={look}
                size={18}
                class="-ms-0.5 rounded-[6px]!"
              />
              <bdi>{value}</bdi>
              <.small
                icon="x"
                label={gettext("Take {$value} away", value: value)}
                op="value_remove"
                key={option["key"]}
                value={value}
                myself={@myself}
                disabled={@disabled}
                class="size-6! border-0! bg-[#f2f1ec]! max-[640px]:size-9!"
              />
            </span>
            <.new_value option={option} state={@state} myself={@myself} disabled={@disabled} />
          </div>
        </div>
        <.small
          icon="trash"
          label={away(option)}
          op="option_remove"
          key={option["key"]}
          myself={@myself}
          disabled={@disabled}
          class="mt-[22px] size-[34px]! max-[640px]:mt-0 max-[640px]:size-11!"
        />
        <UIAdapter.field_error
          errors={wrong(assigns, option["key"])}
          id={cell_id(@id, option["key"]) <> "-problem"}
          class="basis-full"
        />
        <.words
          :for={language <- Enum.drop(@about.languages, 1)}
          id={cell_id(@id, option["key"]) <> "-words-" <> language}
          option={option}
          language={language}
          main={hd(@about.languages)}
          shown?={language == @about.language}
          field={Map.take(assigns, [:state, :disabled])}
        />
        <.looks
          :if={option["values"] != []}
          id={cell_id(@id, option["key"]) <> "-looks"}
          option={option}
          field={Map.take(assigns, [:state, :disabled, :myself])}
          facts={drop_photos(@facts)}
          palette={@palette}
          about={@about}
        />
      </div>

      <p :if={@options == []} class="m-0 text-[11.5px] leading-[1.5] font-medium text-[#6f6d68]">
        {gettext(
          "No options: this product is one variant. Add an option such as Size or Glaze when it comes in more than one kind."
        )}
      </p>

      <%= if !@one? do %>
        <div class="flex flex-wrap items-end gap-2.5 rounded-[12px] bg-[#f6f5f2] px-3.5 py-3">
          <span class="flex-[1_1_120px] self-center text-[12px] max-[640px]:basis-full font-bold text-[#3a382f]">
            {gettext("Set for every variant")}
          </span>
          <.every
            form={@apply}
            name="price"
            label={gettext("Price, {$currency}", currency: @about.currency)}
          />
          <.every :if={@cost?} form={@apply} name="cost" label={gettext("Cost")} />
          <.every :if={@goods?} form={@apply} name="grams" label={gettext("Weight, g")} />
          <UIAdapter.button
            look={:plain}
            type="submit"
            form={@apply}
            label={gettext("Apply")}
            disabled={@disabled}
            data-testid="commerce-editor-apply"
          />
        </div>

        <div role="group" aria-label={gettext("Variants")} class="flex flex-col">
          <div class={[
            "hidden border-b border-[#ecebe6] pb-2 @[600px]:grid",
            columns(@cost?, @goods?)
          ]}>
            <span :for={head <- heads(@cost?, @goods?)} class="text-[11px] font-bold text-[#5c5a54]">
              {head}
            </span>
          </div>
          <.line :for={variant <- @variants} {row(assigns, variant)} />
        </div>
      <% end %>
    </div>
    """
  end

  defp row(assigns, %{"key" => key} = variant) do
    %{
      variant: variant,
      key: key,
      label: Draft.label(variant, assigns.draft),
      field: Map.take(assigns, [:id, :state, :key_errors, :disabled, :myself]),
      about: assigns.about,
      cost?: assigns.cost?,
      goods?: assigns.goods?,
      stock: stock(variant, assigns),
      look: Look.of(assigns.facts, key, variant["values"])
    }
  end

  attr(:variant, :map, required: true)
  attr(:key, :string, required: true)
  attr(:label, :string, default: nil)
  attr(:field, :map, required: true)
  attr(:about, :map, required: true)
  attr(:cost?, :boolean, required: true)
  attr(:goods?, :boolean, required: true)
  attr(:stock, :any, required: true)
  attr(:look, :any, required: true)

  defp one(assigns) do
    ~H"""
    <div
      class="grid grid-cols-2 gap-x-3.5 gap-y-3 sm:grid-cols-3"
      data-testid={"commerce-editor-variant-#{@key}"}
    >
      <.named
        :for={cell <- cells(@cost?, @goods?, ["price", "stock", "sku", "before", "cost", "grams"])}
        cell={cell}
        label={cell_label(cell, @about.currency)}
        row={assigns}
        note={note(cell, assigns)}
      />
      <.kind_settings row={assigns} />
    </div>
    """
  end

  attr(:cell, :string, required: true)
  attr(:label, :string, required: true)
  attr(:row, :map, required: true)
  attr(:note, :string, default: nil)

  defp named(assigns) do
    assigns =
      assign(assigns, :id, cell_id(assigns.row.field.id, "#{assigns.row.key}.#{assigns.cell}"))

    ~H"""
    <div class="min-w-0">
      <UIAdapter.field_wrapper for={@id} label={@label} description={@note}>
        <.cell cell={@cell} row={@row} />
        <UIAdapter.field_error
          errors={wrong(@row.field, "#{@row.key}.#{@cell}")}
          id={@id <> "-problem"}
        />
      </UIAdapter.field_wrapper>
    </div>
    """
  end

  defp line(assigns) do
    assigns =
      assign(assigns,
        errors:
          row_errors(assigns.field, assigns.key, ["kind", "custom" | cells(true, true, cells())])
      )

    ~H"""
    <div
      class="border-b border-[#f0efea] py-2 last:border-b-0"
      data-testid={"commerce-editor-variant-#{@key}"}
    >
      <div class={["grid grid-cols-2 items-center gap-2 @max-[600px]:py-1", columns(@cost?, @goods?)]}>
        <span class="flex min-w-0 items-center gap-2 @max-[600px]:col-span-2">
          <Components.swatch look={@look} size={26} class="rounded-[7px]!" />
          <span class={[
            "min-w-0 text-[12.5px] leading-[1.35] font-bold text-[#17161a]",
            @variant["active"] == "false" && "opacity-60"
          ]}>
            <bdi>{@label}</bdi>
          </span>
          <UIAdapter.chip :if={!@variant["id"]} label={gettext("new")} tone={:info} />
        </span>
        <div :for={cell <- cells(@cost?, @goods?, cells())} class="min-w-0">
          <span
            aria-hidden="true"
            class="mb-1 block text-[11px] font-bold text-[#5c5a54] @[600px]:hidden"
          >
            {cell_label(cell, @about.currency)}
          </span>
          <.cell cell={cell} row={assigns} />
        </div>
        <UIAdapter.toggle_row
          id={cell_id(@field.id, "#{@key}.active")}
          name={input(@field.state, ["variants", @key, "active"])}
          checked={@variant["active"] == "true"}
          disabled={@field.disabled}
          label={gettext("Sell {$variant}", variant: @label)}
          class="@[600px]:[&>span:last-child]:sr-only"
        />
      </div>
      <UIAdapter.field_error
        errors={Enum.uniq(@errors)}
        id={cell_id(@field.id, @key) <> "-problem"}
        class="pt-1.5"
      />
      <.kind_settings row={assigns} />
      <.custom_fields row={assigns} />
    </div>
    """
  end

  defp cells, do: @cells

  attr(:cell, :string, required: true)
  attr(:row, :map, required: true)

  defp cell(%{cell: "stock", row: %{stock: stock}} = assigns) when stock != :typed do
    ~H"""
    <span
      id={cell_id(@row.field.id, "#{@row.key}.stock")}
      class={[
        "flex h-[34px] items-center text-[12.5px] font-bold text-[#17161a]",
        Pieces.mono_font()
      ]}
      title={
        gettext(
          "The stock of a saved variant is changed on the Stock page, where each change is written down"
        )
      }
      data-testid={"commerce-editor-stock-#{@row.key}"}
    >
      {@row.stock}
    </span>
    """
  end

  defp cell(%{cell: cell, row: %{key: key, field: field, variant: variant} = row} = assigns) do
    id = cell_id(field.id, "#{key}.#{cell}")
    many? = row.label != nil

    assigns =
      assign(assigns,
        id: id,
        name: input(field.state, ["variants", key, cell]),
        value: variant[cell],
        wrong: wrong(field, "#{key}.#{cell}") != [],
        problem: if(many?, do: cell_id(field.id, key), else: id) <> "-problem",
        label: Bidi.listed([cell_label(cell, row.about.currency), row.label]),
        off: field.disabled or (cell == "price" and row.about.follows_parts?)
      )

    ~H"""
    <UIAdapter.cell_input
      id={@id}
      name={@name}
      value={if @off and @cell == "price", do: nil, else: @value}
      label={@label}
      placeholder={hint(@cell, @off)}
      digits
      mode={mode(@cell)}
      wrong={@wrong}
      described_by={@problem}
      disabled={@off}
      class={if @row.label, do: "w-full", else: "h-[42px]! w-full px-[13px]! text-[13px]!"}
    />
    """
  end

  defp mode("sku"), do: nil
  defp mode(cell) when cell in ["stock", "grams"], do: "numeric"
  defp mode(_amount), do: "decimal"

  defp hint("price", true), do: gettext("from its parts")
  defp hint("sku", _off), do: gettext("none")
  defp hint(cell, _off) when cell in ["before", "cost", "grams"], do: gettext("none")
  defp hint("stock", _off), do: "0"
  defp hint(_cell, _off), do: nil

  defp cells(cost?, goods?, order) do
    Enum.reject(
      order,
      &((&1 == "cost" and not cost?) or (&1 in ["stock", "grams"] and not goods?))
    )
  end

  defp heads(cost?, goods?) do
    [gettext("Variant")] ++
      Enum.map(cells(cost?, goods?, @cells), &cell_label(&1, nil)) ++ [gettext("On sale")]
  end

  defp cell_label("price", nil), do: gettext("Price")
  defp cell_label("price", currency), do: gettext("Price, {$currency}", currency: currency)
  defp cell_label("sku", _currency), do: gettext("SKU")
  defp cell_label("before", nil), do: gettext("Before")
  defp cell_label("before", _currency), do: gettext("Price before")
  defp cell_label("cost", _currency), do: gettext("Cost")
  defp cell_label("stock", _currency), do: gettext("Stock")
  defp cell_label("grams", nil), do: gettext("Grams")
  defp cell_label("grams", _currency), do: gettext("Weight, g")

  defp note("before", _row), do: gettext("Drawn crossed out beside the price.")
  defp note("cost", _row), do: gettext("Only for you: what one costs you.")
  defp note("stock", %{stock: :typed}), do: gettext("What you have to start with.")
  defp note("sku", _row), do: gettext("Your own code for it, if you have one.")
  defp note(_cell, _row), do: nil

  defp columns(true, true),
    do:
      "@[600px]:grid-cols-[minmax(92px,1.1fr)_minmax(92px,1.2fr)_minmax(58px,0.7fr)_minmax(58px,0.7fr)_minmax(58px,0.7fr)_52px_58px_44px] @[600px]:gap-1.5"

  defp columns(false, true),
    do:
      "@[600px]:grid-cols-[minmax(92px,1.1fr)_minmax(92px,1.2fr)_minmax(58px,0.7fr)_minmax(58px,0.7fr)_52px_58px_44px] @[600px]:gap-1.5"

  defp columns(true, false),
    do:
      "@[600px]:grid-cols-[minmax(92px,1.1fr)_minmax(92px,1.2fr)_minmax(58px,0.7fr)_minmax(58px,0.7fr)_minmax(58px,0.7fr)_44px] @[600px]:gap-1.5"

  defp columns(false, false),
    do:
      "@[600px]:grid-cols-[minmax(92px,1.1fr)_minmax(92px,1.2fr)_minmax(58px,0.7fr)_minmax(58px,0.7fr)_44px] @[600px]:gap-1.5"

  ## Stock

  defp shelf(state) do
    case Held.product(state) do
      nil -> %{}
      %{variants: variants} -> Map.new(variants, &{&1.id, &1.listed.to_sell})
    end
  end

  defp stock(%{"id" => id}, %{shelf: shelf, state: state, about: about}) do
    cond do
      not Held.counted?(state) -> gettext("not counted")
      Held.set?(state) -> to_string(Map.get(shelf, id) || "–")
      id != nil -> to_string(Map.get(shelf, id) || 0)
      about.first_stock? -> :typed
      true -> "0"
    end
  end

  ## What it is called in another language

  attr(:id, :string, required: true)
  attr(:option, :map, required: true)
  attr(:language, :string, required: true)
  attr(:main, :string, required: true)
  attr(:shown?, :boolean, required: true)
  attr(:field, :map, required: true)

  defp words(%{option: %{"key" => key, "words" => words}, language: language} = assigns) do
    assigns =
      assign(assigns,
        said: words[language],
        path: ["options", key, "words", language],
        name: Languages.name(language)
      )

    ~H"""
    <div
      :if={@said}
      hidden={!@shown?}
      data-language={@language}
      data-testid={"commerce-editor-option-words-#{@option["key"]}-#{@language}"}
      class={[
        "min-w-0 basis-full flex-col gap-2 rounded-[10px] bg-[#f2f1ec] px-3 py-2.5",
        @shown? && "flex"
      ]}
    >
      <p class="m-0 text-[11.5px] leading-[1.5] font-medium text-[#5c5a54]">
        {gettext(
          "What buyers who read {$language} see. An empty box shows the word in {$main}. Orders, codes and filters stay the same.",
          language: @name,
          main: Languages.name(@main)
        )}
      </p>
      <div class="flex flex-wrap gap-x-3 gap-y-2">
        <.word
          id={@id <> "-name"}
          name={input(@field.state, @path ++ ["name"])}
          value={@said["name"]}
          of={@option["name"]}
          label={gettext("{$option} in {$language}", option: called(@option), language: @name)}
          disabled={@field.disabled}
          strong?
        />
        <.word
          :for={{value, at} <- Enum.with_index(@option["values"])}
          id={"#{@id}-#{at}"}
          name={input(@field.state, @path ++ ["values", Draft.posted_as(value)])}
          value={@said["values"][value]}
          of={value}
          label={gettext("{$option} in {$language}", option: value, language: @name)}
          disabled={@field.disabled}
        />
      </div>
    </div>
    """
  end

  attr(:id, :string, required: true)
  attr(:name, :string, required: true)
  attr(:value, :string, required: true)
  attr(:of, :string, required: true)
  attr(:label, :string, required: true)
  attr(:disabled, :boolean, default: false)
  attr(:strong?, :boolean, default: false)

  defp word(assigns) do
    ~H"""
    <div class="w-[132px] max-[640px]:w-auto max-[640px]:flex-[1_1_132px]">
      <span
        aria-hidden="true"
        class={[
          "mb-1 block truncate text-[11px]",
          (@strong? && "font-bold text-[#3a382f]") || "font-semibold text-[#5c5a54]"
        ]}
      >
        <bdi>{if Draft.blank?(@of), do: gettext("Option"), else: @of}</bdi>
      </span>
      <UIAdapter.cell_input
        id={@id}
        name={@name}
        value={@value}
        label={@label}
        placeholder={@of}
        maxlength={40}
        disabled={@disabled}
        class="w-full"
      />
    </div>
    """
  end

  defp called(%{"name" => name}),
    do: if(Draft.blank?(name), do: gettext("Option"), else: name)

  ## What a value looks like

  defp drop_photos(facts), do: %{facts | main: nil, shared: nil, photos: %{}}

  attr(:id, :string, required: true)
  attr(:option, :map, required: true)
  attr(:field, :map, required: true)
  attr(:facts, :map, required: true)
  attr(:palette, :list, required: true)
  attr(:about, :map, required: true)

  defp looks(%{field: %{state: %{static: %{id: form}}}, option: %{"key" => key}} = assigns) do
    assigns = assign(assigns, names: "#{form}-names-#{key}", key: key)

    ~H"""
    <details
      id={@id}
      phx-mounted={JS.ignore_attributes(["open"])}
      class="min-w-0 basis-full"
      data-testid={"commerce-editor-looks-#{@key}"}
    >
      <summary class="inline-flex min-h-[30px] cursor-pointer items-center rounded-[8px] text-[12px] font-bold text-[#4f4bcc] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#5b57d6] max-[640px]:min-h-11">
        {gettext("Colours and pictures")}
      </summary>
      <p class="m-0 mt-1 text-[11.5px] leading-[1.5] font-medium text-[#6f6d68]">
        {gettext(
          "What stands for a value in lists and in the shop, beside its name. A photo of the variant or of the product is shown before it."
        )}
      </p>
      <ul class="m-0 mt-1 flex list-none flex-col p-0">
        <li
          :for={{value, at} <- Enum.with_index(@option["values"])}
          class="flex flex-wrap items-center gap-x-2.5 gap-y-2 border-b border-[#ecebe6] py-2.5 last:border-b-0"
          data-testid={"commerce-editor-look-#{@key}-#{at}"}
        >
          <Components.swatch
            look={Look.of(@facts, nil, %{@key => value})}
            size={34}
            class="rounded-[10px]!"
          />
          <UIAdapter.cell_input
            id={"#{@id}-#{at}-name"}
            name={"value-#{at}"}
            form={@names}
            value={value}
            label={gettext("The name of {$value}", value: value)}
            maxlength={40}
            disabled={@field.disabled}
            class="w-[130px]! max-[640px]:flex-1"
            phx-blur={rename(@key, value, @field.myself)}
            phx-keydown={rename(@key, value, @field.myself)}
            phx-key="Enter"
          />
          <Color.control
            id={"#{@id}-#{at}-color"}
            name={input(@field.state, ["options", @key, "looks", Draft.posted_as(value)])}
            typed={@option["looks"][value]["color"]}
            shown={Look.of(@facts).color}
            palette={@palette}
            label={gettext("Colour of {$value}", value: value)}
            disabled={@field.disabled}
          />
          <.live_component
            :if={@about.site_id && !@field.disabled}
            module={PhotoPicker}
            id={"#{@id}-#{at}-picture"}
            add_id={"#{@id}-#{at}-picture-add"}
            site_id={@about.site_id}
            current_user={@field.state.current_user}
            opened={@field.state.opened}
            empty?={false}
            target={@field.myself}
            say={gettext("Picture for {$value}", value: value)}
            value={%{op: "value_picture", key: @key, name: value}}
          />
          <.small
            :if={@option["looks"][value]["media_id"]}
            icon="x"
            label={gettext("Take the picture of {$value} away", value: value)}
            op="value_bare"
            key={@key}
            value={value}
            myself={@field.myself}
            disabled={@field.disabled}
          />
        </li>
      </ul>
    </details>
    """
  end

  defp rename(key, value, target),
    do: JS.push("editor", target: target, value: %{op: "value_rename", option: key, name: value})

  ## The pieces beside the grid

  defp new_value(%{state: %{static: %{id: id}}, option: %{"key" => key}} = assigns) do
    assigns = assign(assigns, :form, "#{id}-value-#{key}")

    ~H"""
    <UIAdapter.cell_input
      id={@form <> "-text"}
      name="value"
      form={@form}
      label={new_value_label(@option)}
      placeholder={gettext("New value")}
      maxlength={200}
      disabled={@disabled}
      class="w-[120px]! max-[640px]:w-auto! max-[640px]:min-w-[130px] max-[640px]:flex-1"
      phx-blur={
        JS.push("editor",
          target: @myself,
          value: %{op: "value_add", key: @option["key"]}
        )
        |> JS.dispatch("click", to: "##{@form}-empty")
      }
    />
    <UIAdapter.button
      look={:plain}
      type="submit"
      form={@form}
      label={gettext("Add")}
      disabled={@disabled}
    />
    """
  end

  defp new_value_label(%{"name" => name}) do
    if Draft.blank?(name),
      do: gettext("A new value for this option"),
      else: gettext("A new value for {$option}", option: name)
  end

  defp away(%{"name" => name}) do
    if Draft.blank?(name),
      do: gettext("Take this option away"),
      else: gettext("Take the option {$name} away", name: name)
  end

  attr(:form, :string, required: true)
  attr(:name, :string, required: true)
  attr(:label, :string, required: true)

  defp every(assigns) do
    ~H"""
    <div class="w-[92px] max-[640px]:w-auto max-[640px]:flex-[1_1_84px]">
      <span aria-hidden="true" class="mb-1 block text-[11px] font-bold text-[#5c5a54]">{@label}</span>
      <UIAdapter.cell_input
        id={"#{@form}-#{@name}"}
        name={@name}
        form={@form}
        label={gettext("{$what}, for every variant", what: @label)}
        placeholder={gettext("unchanged")}
        digits
        mode="decimal"
      />
    </div>
    """
  end

  attr(:row, :map, required: true)

  defp kind_settings(%{row: %{about: %{variant_kind: nil}}} = assigns), do: ~H""

  defp kind_settings(%{row: %{field: field, key: key, about: about, variant: variant}} = assigns) do
    settings =
      Map.merge(field, %{
        __changed__: nil,
        id: cell_id(field.id, "#{key}.kind"),
        name: input(field.state, ["variants", key, "kind"]),
        value: variant["kind"]
      })

    assigns =
      assign(assigns, settings: settings, options: %{options: [struct: about.variant_kind]})

    ~H"""
    <div class="col-span-full mt-2 rounded-[12px] border border-[#ecebe6] bg-[#faf9f6] p-3">
      {StructFields.render(@settings, @options)}
    </div>
    """
  end

  attr(:row, :map, required: true)

  defp custom_fields(%{row: %{about: %{custom: %{variant: [_one | _more] = asked}}}} = assigns) do
    %{row: %{field: field, key: key}} = assigns

    assigns =
      assign(assigns,
        asked: asked,
        name: input(field.state, ["variants", key, "custom"]),
        pick: fn of ->
          &JS.push("editor",
            value: %{op: "variant_file", key: key, field: of, url: &1},
            target: field.myself
          )
        end
      )

    ~H"""
    <div class="col-span-full mt-2 rounded-[12px] border border-[#ecebe6] bg-[#faf9f6] p-3">
      <CustomFields.boxes
        id={cell_id(@row.field.id, "#{@row.key}.custom")}
        name={@name}
        entries={@asked}
        held={@row.variant["custom"]}
        site_id={@row.about.site_id}
        user={@row.field.state.current_user}
        opened={@row.field.state.opened}
        pick={@pick}
        disabled={@row.field.disabled}
      />
    </div>
    """
  end

  defp custom_fields(assigns), do: ~H""

  @doc "Whether another option can be added."
  @spec room?(map()) :: boolean()
  def room?(state) do
    draft = Draft.held(state)
    length(draft["options"]) < Content.limits().options and draft["parts"] == []
  end
end
