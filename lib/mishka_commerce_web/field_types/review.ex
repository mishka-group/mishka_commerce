# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.Review do
  @moduledoc """
  The last step of a wizard: everything filled in so far, step by step, each with a "Change" that goes back to
  it. A field of its own in the last step, which saves nothing:

      field :review, MishkaCommerceWeb.FieldTypes.Review do
        virtual true
      end

  What a field holds is worded by `MishkaCommerceWeb.FormTemplates.Shown`. An empty field says "Not set".
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FormTemplates.Shown
  alias MishkaCommerceWeb.UIAdapter
  alias MishkaGervaz.Form.Web.State.Helpers, as: StateHelpers
  alias MishkaGervaz.Helpers

  @impl true
  def render(%{static: %{steps: steps, groups: groups}, state: state} = assigns, field) do
    parts =
      steps
      |> Enum.map(&{&1, fields(&1, steps, groups)})
      |> Enum.take_while(fn {_step, fields} ->
        not Enum.any?(fields, &(&1.name == field.name))
      end)
      |> Enum.map(fn {step, fields} ->
        %{name: step.name, label: Helpers.get_ui_label(step), rows: Shown.rows(fields, state)}
      end)

    assigns = assign(assigns, :parts, Enum.reject(parts, &(&1.rows == [])))

    ~H"""
    <div id={@id} data-heads-itself data-role="commerce-review" class="grid gap-3">
      <section
        :for={part <- @parts}
        class="rounded-[12px] border border-[#ecebe6] bg-white px-3.5 pt-2.5 pb-1"
      >
        <div class="flex items-center justify-between gap-3">
          <h3 class="m-0 text-[12.5px] font-bold text-[#17161a]">{part.label}</h3>
          <UIAdapter.button
            look={:plain}
            type="button"
            label={gettext("Change")}
            aria-label={gettext("Change {$part}", part: part.label)}
            phx-click="goto_step"
            phx-value-step={part.name}
            phx-target={@myself}
          />
        </div>
        <UIAdapter.facts rows={part.rows} />
      </section>
    </div>
    """
  end

  defp fields(step, steps, groups) do
    groups
    |> StateHelpers.groups_for_step(steps, step.name)
    |> Enum.flat_map(&Map.get(&1, :resolved_fields, []))
  end

  @impl true
  def parse_params(_value, _config), do: nil

  @impl true
  def default_ui, do: %{type: :review}
end
