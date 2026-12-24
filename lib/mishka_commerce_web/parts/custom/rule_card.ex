# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Custom.RuleCard do
  @moduledoc """
  The pieces of the page Rules: a rule in the list, the parts of the one that is chosen, what trying it out found, a template, and
  the switches of one area.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Parts.Custom.RuleWords

  attr(:rule, :map, required: true)
  attr(:said, :map, required: true, doc: "`RuleWords.said/2`")
  attr(:chosen, :boolean, required: true)

  @doc "A rule in the list: its switch, what it does in words, and how it ran. A press chooses it."
  @spec line(map()) :: Phoenix.LiveView.Rendered.t()
  def line(assigns) do
    ~H"""
    <div
      class={[
        "flex items-start gap-3 rounded-[13px] border-[1.5px] px-3.5 py-[13px] transition-colors",
        if(@chosen, do: "border-[#5b57d6] bg-[#faf9ff]", else: "border-[#ecebe6] bg-white")
      ]}
      data-testid={"commerce-rules-rule-#{@rule.id}"}
    >
      <Components.toggle
        id={"commerce-rules-turn-#{@rule.id}"}
        on={@rule.on}
        label={@rule.name}
        phx-click="turn"
        phx-value-id={@rule.id}
        phx-value-on={to_string(!@rule.on)}
      />
      <button
        type="button"
        phx-click="pick"
        phx-value-id={@rule.id}
        aria-pressed={to_string(@chosen)}
        class="block min-w-0 flex-1 cursor-pointer border-0 bg-transparent p-0 text-start"
      >
        <span class="flex flex-wrap items-center gap-2">
          <bdi class={[
            "text-[13.5px] font-bold [overflow-wrap:anywhere]",
            if(@rule.on, do: "text-[#17161a]", else: "text-[#6f6d68]")
          ]}>{@rule.name}</bdi>
          <Components.pill
            :if={@rule.failed > 0}
            entry={Design.pill(:bad, RuleWords.failed(@rule.failed))}
          />
        </span>
        <span class={[
          "mt-1 flex flex-wrap gap-x-2 text-[12.5px] leading-[1.55] font-medium [overflow-wrap:anywhere]",
          if(@rule.on, do: "text-[#3a382f]", else: "text-[#76736c]")
        ]}>
          <span :for={{word, text} <- words(@said)}>
            <span class={["font-extrabold", @rule.on && "text-[#4f4bcc]"]}>{word}</span>
            <bdi>{text}</bdi>
          </span>
        </span>
        <span class="mt-[5px] block text-[11.5px] font-medium text-[#6f6d68]">
          <span :if={!@rule.on} class="font-bold">{gettext("Off.")}</span>
          {RuleWords.ran(@rule)}
        </span>
      </button>
      <span class={[
        "mt-1 flex-none rtl:-scale-x-100",
        if(@chosen, do: "text-[#5b57d6]", else: "text-[#8a877f]")
      ]}>
        <Components.glyph name="chevr" size={15} stroke="2" />
      </span>
    </div>
    """
  end

  defp words(%{when: event, ifs: ifs, thens: thens}) do
    [
      {gettext("When"), event},
      ifs != [] && {gettext("If"), Localized.list(ifs)},
      {gettext("Then"), Localized.list(thens)}
    ]
    |> Enum.filter(& &1)
  end

  attr(:rule, :map, required: true)
  attr(:said, :map, required: true)

  @doc "When, if and then of the chosen rule, one under the other."
  @spec parts(map()) :: Phoenix.LiveView.Rendered.t()
  def parts(assigns) do
    ~H"""
    <div class="mt-2.5 flex flex-col" data-testid="commerce-rules-parts">
      <.part word={gettext("When")} rows={[@said.when]} note={@rule.event} code />
      <.part
        word={gettext("If")}
        rows={if @said.ifs == [], do: [gettext("Always")], else: @said.ifs}
        note={if match?([_one, _two | _], @said.ifs), do: gettext("all of them hold")}
      />
      <.part
        word={gettext("Then")}
        rows={@said.thens}
        note={if match?([_one, _two | _], @said.thens), do: gettext("one after the other")}
      />
    </div>
    """
  end

  attr(:word, :string, required: true)
  attr(:rows, :list, required: true)
  attr(:note, :string, default: nil)
  attr(:code, :boolean, default: false)

  defp part(assigns) do
    ~H"""
    <div class="grid grid-cols-[56px_minmax(0,1fr)] gap-2.5 border-0 border-b border-solid border-[#f0efea] py-[9px]">
      <span class="pt-0.5 text-[11px] font-extrabold text-[#4f4bcc]">{@word}</span>
      <span class="min-w-0">
        <bdi
          :for={row <- @rows}
          class="block text-[12.5px] font-semibold [overflow-wrap:anywhere] text-[#17161a]"
        >{row}</bdi>
        <bdi
          :if={@note}
          dir={@code && "ltr"}
          class={["mt-0.5 block text-[10.5px] text-[#6f6d68]", @code && Components.mono_font()]}
        >{@note}</bdi>
      </span>
    </div>
    """
  end

  attr(:found, :any, required: true, doc: "the answer of `MishkaCommerce.Custom.Rules.try_out/2`")
  attr(:event, :string, required: true)

  @doc "What the rule would have done, with some of the records it fits."
  @spec tried(map()) :: Phoenix.LiveView.Rendered.t()
  def tried(%{found: {:error, sentence}} = assigns) do
    assigns = assign(assigns, sentence: sentence)

    ~H"""
    <div
      role="status"
      class="mt-2.5 rounded-xl border border-[#f1dfae] bg-[#fdf3dc] px-[13px] py-[11px] text-[12.5px] font-semibold text-[#8a5a00]"
      data-testid="commerce-rules-tried"
    >
      {@sentence}
    </div>
    """
  end

  def tried(%{found: {:ok, tried}} = assigns) do
    assigns = assign(assigns, tried: tried)

    ~H"""
    <div
      role="status"
      class="mt-2.5 rounded-xl border border-[#dcdaf7] bg-[#faf9ff] px-[13px] py-[11px]"
      data-testid="commerce-rules-tried"
    >
      <div class="text-[12.5px] font-semibold text-[#3a382f]">{RuleWords.tried(@tried, @event)}</div>
      <div class="mt-1 text-[11.5px] font-medium text-[#6f6d68]">
        {gettext("This is only a count. Nothing was done to any of them.")}
      </div>
      <div :if={@tried.some != []} class="mt-2 flex flex-wrap gap-1.5">
        <.link
          :for={one <- @tried.some}
          navigate={one.link}
          class="rounded-full border border-[#ecebe6] bg-white px-2.5 py-1 text-[11px] font-bold text-[#3a382f] no-underline"
        >
          <bdi>{one.called}</bdi>
        </.link>
      </div>
    </div>
    """
  end

  attr(:template, :map, required: true)
  attr(:said, :map, required: true)

  @doc "A template: a press opens the form filled in."
  @spec template(map()) :: Phoenix.LiveView.Rendered.t()
  def template(assigns) do
    ~H"""
    <button
      type="button"
      phx-click="template"
      phx-value-key={@template.key}
      class="mk-card flex min-w-0 cursor-pointer flex-col items-start gap-[7px] rounded-xl border border-[#ecebe6] bg-white p-[13px] text-start"
      data-testid={"commerce-rules-template-#{@template.key}"}
    >
      <Components.tile icon={@template.icon} size={30} />
      <span class="text-[12.5px] font-bold text-[#17161a]">{@template.name}</span>
      <span class="flex flex-col text-[11.5px] leading-normal font-medium [overflow-wrap:anywhere] text-[#5c5a54]">
        <span :for={{word, text} <- words(@said)}>
          <span class="font-extrabold">{word}</span> <bdi>{text}</bdi>
        </span>
      </span>
      <span class="mt-auto text-[11px] font-medium text-[#6f6d68]">{@template.why}</span>
    </button>
    """
  end

  attr(:group, :map, required: true, doc: "one of `MishkaCommerce.Custom.BuiltIn.groups/1`")
  attr(:to, :string, required: true)

  @doc "The switches of one area, with the way to the page they live on."
  @spec group(map()) :: Phoenix.LiveView.Rendered.t()
  def group(assigns) do
    ~H"""
    <div
      class="min-w-0 rounded-xl border border-[#ecebe6] bg-white p-3.5"
      data-testid="commerce-rules-group"
    >
      <div class="flex items-center gap-2.5">
        <Components.tile icon={@group.icon} tone={:mute} size={30} />
        <span class="min-w-0 flex-1">
          <span class="block text-[13px] font-bold text-[#17161a]">{@group.name}</span>
          <span class="block text-[11px] font-medium text-[#6f6d68]">
            {gettext("{$on} of {$all} on",
              on: Enum.count(@group.rows, & &1.on),
              all: length(@group.rows)
            )}
          </span>
        </span>
        <.link navigate={@to} class="text-[11.5px] font-bold text-[#4f4bcc] no-underline">
          {gettext("Open {$page}", page: @group.page)}
        </.link>
      </div>
      <div class="mt-1.5">
        <Components.toggle_row
          :for={row <- @group.rows}
          id={"commerce-rules-setting-#{row.key}"}
          on={row.on}
          title={row.label}
          help={row.help}
          testid={"commerce-rules-setting-#{row.key}"}
          phx-click="setting"
          phx-value-key={row.key}
        />
      </div>
    </div>
    """
  end
end
