# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Cards.ProviderCard do
  @moduledoc """
  A way to pay, an email sender or any other service a store connects
  (`MishkaCommerceWeb.Templates.Gallery`):

      %{name: "Stripe", icon: "card", tone: :blue, state: :connected, sub: "Cards, Apple Pay, Google Pay",
        facts: [{"Paid this week", "$4,210"}, {"Fee", "2.9% + 30¢"}, {"Refunds", "2"}],
        account: "acct_1N…9dQ", alert: "Not finished", plugin: false, store: "Kiln & Co.", ready?: true}

  `state` is one of the `:provider` words of `MishkaCommerceWeb.Design`. One that is not connected
  (`ready?: false`) stands on a quiet ground, and an `alert` is what the seller still has to do. The resource's row actions are its buttons. An account's
  number is given already cut short: a key never comes here.
  """

  use Phoenix.Component

  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Templates.Parts

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div
      id={@id}
      class={["flex h-full flex-col gap-3 p-4", @entry[:ready?] == false && "bg-[#faf9f6]"]}
    >
      <div class="flex items-start gap-3">
        <Components.tile
          icon={@entry[:icon] || "plug"}
          tone={@entry[:tone] || :info}
          image={@entry[:image]}
          size={38}
        />
        <div class="min-w-0 flex-1">
          <div class="flex flex-wrap items-center gap-2">
            <span class="text-[13.5px] font-bold text-[#17161a]">{@entry.name}</span>
            <Components.state_pill kind={:provider} state={@entry.state} />
            <Components.chip :if={@entry[:plugin]} plugin>{@entry.plugin}</Components.chip>
          </div>
          <div :if={@entry[:sub]} class="mt-0.5 text-[11px] font-medium text-[#6f6d68]">
            {@entry.sub}
          </div>
          <Components.store_label :if={@entry[:store]} name={@entry.store} class="mt-0.5" />
        </div>
      </div>
      <dl :if={@entry[:facts]} class="m-0 grid grid-cols-3 gap-2">
        <div :for={{label, value} <- @entry.facts} class="min-w-0">
          <dt class="truncate text-[10.5px] font-bold text-[#6f6d68]">{label}</dt>
          <dd class="m-0 mt-0.5 truncate text-[12.5px] font-bold text-[#17161a]">{value}</dd>
        </div>
      </dl>
      <div
        :if={@entry[:alert]}
        class={[
          "rounded-[9px] px-2.5 py-1.5 text-[11.5px] font-bold",
          Design.tone(:warn).bg,
          Design.tone(:warn).fg
        ]}
      >
        {@entry.alert}
      </div>
      <div class="mt-auto flex items-center justify-between gap-2">
        <span class={["truncate text-[11px] text-[#6f6d68]", Components.mono_font()]}>
          {@entry[:account]}
        </span>
        <Parts.row_buttons
          :if={@table.actions?}
          table={@table}
          record={@record}
          class="flex-none empty:hidden max-[640px]:[&_button]:min-h-11"
        />
      </div>
    </div>
    """
  end
end
