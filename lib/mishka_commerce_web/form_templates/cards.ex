# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FormTemplates.Cards do
  @moduledoc """
  A form on a page, drawn as cards: each group is a white card with its label as the heading and its
  description under it. For the settings pages: a store's settings, tax, the storefront's switches.

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end

  The save row shows only while the form holds changes. A card of switches needs no save row at all: each
  switch with `extra %{look: :row, saves: :at_once}` saves as it is pressed.

  ## A save for each card

  `card/1` mounts one form for one group, so each card saves by itself and a mistake in one never stops
  another. A save sends that card's fields only:

      <Cards.card
        :for={group <- [:checkout, :tax, :reminders]}
        id="commerce-settings"
        group={group}
        resource={MishkaCommerce.Store.StoreRules}
        record_id={@rules.id}
        current_user={@current_user}
      />

  In a window or a drawer the form is drawn with no cards, so one resource serves both.
  """

  use MishkaGervaz.Form.Behaviours.Template
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FormTemplates.Gates
  alias MishkaGervaz.Form.Web.Live

  @doc "What makes each group of a form inside a white card, on a page and not in a window or a drawer."
  @spec chrome() :: String.t()
  def chrome do
    "[&:not([data-role=gervaz-panel-body]_*)_[data-group]]:rounded-[16px] [&:not([data-role=gervaz-panel-body]_*)_[data-group]]:border [&:not([data-role=gervaz-panel-body]_*)_[data-group]]:border-[#ecebe6] [&:not([data-role=gervaz-panel-body]_*)_[data-group]]:bg-white [&:not([data-role=gervaz-panel-body]_*)_[data-group]]:p-5 [&:not([data-role=gervaz-panel-body]_*)_[data-group]]:shadow-[0_1px_2px_rgba(30,28,24,0.04)]"
  end

  @impl true
  def name, do: :commerce_cards

  @impl true
  def label, do: gettext("Cards")

  @impl true
  def icon, do: "grid"

  @impl true
  def render(assigns) do
    assigns = assign(assigns, :alone?, assigns[:body] not in [nil, []])

    ~H"""
    <div
      data-role="commerce-form-cards"
      class={[
        "[&:not([data-role=gervaz-panel-body]_*)_[data-dirty=false]_[data-role=gervaz-form-submit]]:hidden",
        (@alone? &&
           "rounded-[16px] border border-[#ecebe6] bg-white p-5 shadow-[0_1px_2px_rgba(30,28,24,0.04)]") ||
          chrome()
      ]}
    >
      {Gates.standard(assigns)}
    </div>
    """
  end

  attr(:id, :string, required: true, doc: "of the page's cards; the form is `<id>-<group>`")
  attr(:group, :atom, required: true)
  attr(:resource, :atom, required: true)
  attr(:current_user, :any, required: true)
  attr(:record_id, :any, default: nil)
  attr(:defaults, :map, default: %{})

  @doc "One group of a form as a card that saves by itself."
  def card(assigns) do
    ~H"""
    <.live_component
      module={Live}
      id={"#{@id}-#{@group}"}
      resource={@resource}
      current_user={@current_user}
      record_id={@record_id}
      defaults={@defaults}
      notify_dirty
    >
      <:body :let={form}>
        <Live.group form={form} name={@group} />
      </:body>
    </.live_component>
    """
  end
end
