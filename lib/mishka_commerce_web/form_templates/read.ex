# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FormTemplates.Read do
  @moduledoc """
  A record to read, not to change: each group of the form as a card of labels and values, with no control in
  it and nothing to save. For the pages of one order, customer, payment, shipment or cart.

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Read
      end

  The fields are declared as in any form, so labels, options and who sees what are said once. The words are
  `MishkaCommerceWeb.FormTemplates.Shown`'s, "Not set" for an empty one. A secret says only that it is set.
  In a window or a drawer the groups have no card round them.
  """

  use MishkaGervaz.Form.Behaviours.Template
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FormTemplates.Shown
  alias MishkaCommerceWeb.UIAdapter
  alias MishkaGervaz.Form.Templates.Standard
  alias MishkaGervaz.Helpers

  @impl true
  def name, do: :commerce_read

  @impl true
  def label, do: gettext("Details")

  @impl true
  def icon, do: "eye"

  @impl true
  def render(%{state: %{loading: :denied}} = assigns), do: Standard.render(assigns)
  def render(%{state: %{form: nil}} = assigns), do: Standard.render_loading(assigns)

  def render(%{static: static, state: state} = assigns) do
    groups =
      for group <- static.groups,
          rows = group |> Map.get(:resolved_fields, []) |> Shown.rows(state),
          rows != [] do
        %{
          name: group.name,
          label: Helpers.translate_text(Map.get(group, :resolved_label)),
          note: Helpers.translate_text(get_in(group, [:ui, :description])),
          rows: rows
        }
      end

    assigns = assign(assigns, :groups, groups)

    ~H"""
    <div id={@static.id <> "-form-wrapper"} data-role="commerce-form-read" class="grid gap-4">
      <section
        :for={group <- @groups}
        data-group={group.name}
        class="rounded-[16px] border border-[#ecebe6] bg-white p-5 shadow-[0_1px_2px_rgba(30,28,24,0.04)] in-data-[role=gervaz-panel-body]:border-0 in-data-[role=gervaz-panel-body]:p-0 in-data-[role=gervaz-panel-body]:shadow-none"
      >
        <h3
          :if={group.label}
          class="m-0 font-['Space_Grotesk',sans-serif] text-[15px] leading-[1.45] font-semibold text-[#17161a]"
        >
          {group.label}
        </h3>
        <p :if={group.note} class="m-0 mt-0.5 text-[11.5px] font-medium text-[#6f6d68]">
          {group.note}
        </p>
        <UIAdapter.facts rows={group.rows} testid={@static.id} class="mt-1.5" />
      </section>
    </div>
    """
  end
end
