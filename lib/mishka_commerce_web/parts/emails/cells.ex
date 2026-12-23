# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Emails.Cells do
  @moduledoc """
  The cells and the headings of "What the shop sends" (`MishkaCommerce.Mail.EmailRow`), and the words of its forms.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Mail.Kind
  alias MishkaCommerceWeb.Components
  alias Phoenix.LiveView.JS

  @doc "A word of Commerce or of a plugin, in the reader's language."
  @spec words(String.t() | nil) :: String.t() | nil
  def words(nil), do: nil
  def words(text), do: Gettext.dgettext(MishkaCmsCore.Gettext, "default", text)

  @doc "What an email is called, with a button that shows it beside the list."
  @spec email(map()) :: Phoenix.LiveView.Rendered.t()
  def email(row) do
    assigns = %{__changed__: nil, row: row}

    ~H"""
    <button
      type="button"
      id={"commerce-email-" <> @row.id}
      phx-click={press(@row.id)}
      aria-pressed={to_string(@row.place == 0)}
      data-role="commerce-email-pick"
      data-testid={"commerce-email-" <> @row.id}
      class="flex min-h-9 w-full min-w-0 cursor-pointer items-center gap-[11px] border-0 bg-transparent p-0 text-start text-inherit max-[640px]:min-h-11"
    >
      <Components.tile icon={@row.icon} tone={if @row.on, do: :info, else: :mute} size={32} />
      <span class="min-w-0">
        <span class="flex flex-wrap items-center gap-1.5 text-[12.5px] font-bold text-[#17161a]">
          {@row.name}
          <span
            :if={@row.plugin}
            title={gettext("Added by the plugin {$plugin}", plugin: words(@row.plugin))}
            class="inline-flex text-[#4f4bcc]"
          >
            <Components.glyph name="puzzle" size={12} />
            <span class="sr-only">
              {gettext("Added by the plugin {$plugin}", plugin: words(@row.plugin))}
            </span>
          </span>
          <span
            :if={@row.missing != []}
            class="inline-flex items-center gap-1 rounded-[6px] bg-[#fdf3dc] px-1.5 text-[10.5px] font-bold text-[#8a5a00]"
          >
            {gettext("Not in {$languages}",
              languages: @row.missing |> Enum.map(&String.upcase/1) |> Localized.list()
            )}
          </span>
        </span>
        <span class="mt-0.5 block text-[11.5px] font-medium text-[#6f6d68]">{@row.goes}</span>
      </span>
    </button>
    """
  end

  defp press(id) do
    {"aria-pressed", "false"}
    |> JS.set_attribute(to: "[data-role=commerce-email-pick]")
    |> JS.set_attribute({"aria-pressed", "true"})
    |> JS.push("pick", value: %{email: id})
  end

  @doc "How many went in 30 days, or that it is off."
  @spec sent(map()) :: Phoenix.LiveView.Rendered.t()
  def sent(row) do
    assigns = %{__changed__: nil, row: row}

    ~H"""
    <span class={["text-[12.5px] font-bold tabular-nums", ink(@row.on)]}>
      {count(@row)}<span
        :if={@row.on and not (@row.later and @row.sent == 0)}
        class="sr-only max-[980px]:not-sr-only max-[980px]:font-medium"
      >{" "}{gettext("sent in 30 days")}</span>
    </span>
    """
  end

  defp count(%{on: false}), do: gettext("off")
  defp count(%{later: true, sent: 0}), do: gettext("soon")
  defp count(%{sent: sent}), do: Localized.number(sent)

  @doc "How many of them were opened. Empty while nothing tells it."
  @spec opened(map()) :: Phoenix.LiveView.Rendered.t()
  def opened(row) do
    assigns = %{__changed__: nil, row: row}

    ~H"""
    <span :if={@row.on and @row.opened} class={["text-[12.5px] font-semibold", ink(@row.on)]}>
      {percent(@row.opened)}<span class="sr-only max-[980px]:not-sr-only max-[980px]:font-medium">{" "}{gettext(
        "opened"
      )}</span>
    </span>
    """
  end

  @doc "A share from 0 to 1 as a percentage."
  @spec percent(float()) :: String.t()
  def percent(share), do: Localized.number(share, format: :percent)

  defp ink(true), do: "text-[#17161a]"
  defp ink(_off), do: "text-[#a8a5a0]"

  @doc "The switch of an email."
  @spec switch(map()) :: map()
  def switch(%{id: id, on: on?, name: name}),
    do: %{id: id, on: on?, label: gettext("Send {$email}", email: name)}

  @doc "The heading an email stands under."
  @spec group(map()) :: %{key: String.t(), label: String.t()}
  def group(%{group: group}), do: %{key: group, label: heading(group)}

  defp heading("orders"), do: gettext("Orders")
  defp heading("money"), do: gettext("Money")
  defp heading("returns"), do: gettext("Returns")
  defp heading("carts"), do: gettext("Carts")
  defp heading("buyers"), do: gettext("Buyers")
  defp heading(_other), do: gettext("Other")

  @doc "What the list can be narrowed to."
  @spec show_options() :: [{String.t(), String.t()}]
  def show_options,
    do: [
      {gettext("Not written in every language"), "missing"},
      {gettext("Switched off"), "off"}
    ]

  @doc "What may stand in braces in the email of the form."
  @spec words_help(map()) :: String.t()
  def words_help(%{defaults: %{braces: braces}}) when is_list(braces) do
    gettext("These are filled in for each buyer: {$words}. {$name} is their first name.",
      words: Enum.map_join(braces, ", ", &"{#{&1}}"),
      name: "{name}"
    )
  end

  def words_help(_state), do: nil

  @doc "The emails of a store to pick from."
  @spec choices([Kind.t()]) :: [{String.t(), String.t()}]
  def choices(kinds), do: Enum.map(kinds, &{words(&1.label), &1.key})
end
