# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FormTemplates.Confirm do
  @moduledoc """
  A short form that confirms something: a reason, a word to type, a switch. The form's own words are in its
  `header` or a notice; the fields follow, one under another. In a `MishkaCommerceWeb.Shared.FormWindow` it
  opens as the design's confirm: 440px wide, no tile, its buttons on white at the end.

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Confirm
      end

  A question that asks for nothing, or for one word or one reason and no more, needs no form: it is the core's
  `MishkaCmsCoreWeb.Live.Admin.Ask`.
  """

  use MishkaGervaz.Form.Behaviours.Template
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.UIAdapter.Pieces
  alias MishkaGervaz.Form.Templates.Standard

  @impl true
  def name, do: :commerce_confirm

  @impl true
  def label, do: gettext("Confirm")

  @impl true
  def icon, do: "check"

  @impl true
  def render(assigns) do
    ~H"""
    <div data-role="commerce-form-confirm" class="[&_[data-role=gervaz-form-groups]]:space-y-3">
      {Standard.render(assigns)}
    </div>
    """
  end

  @doc "The window's class options for a confirm (`MishkaCommerceWeb.UIAdapter.window/1`)."
  @spec chrome() :: map()
  def chrome do
    %{
      radius_class: "sm:rounded-[18px]",
      head_class: "flex flex-none items-start gap-3 px-[22px] pt-[22px] pb-1.5",
      tile_class: "hidden",
      title_class: [
        Pieces.space_font(),
        "m-0 text-[17px] leading-[1.45] font-semibold tracking-[-0.01em] text-[#17161a]"
      ],
      sub_class: "m-0 mt-1.5 text-[12.5px] leading-[1.6] font-medium text-[#5c5a54]",
      body_class: "px-[22px] pt-2 pb-1",
      footer_class: "flex flex-wrap items-center gap-2 px-[22px] pt-3 pb-[18px]"
    }
  end
end
