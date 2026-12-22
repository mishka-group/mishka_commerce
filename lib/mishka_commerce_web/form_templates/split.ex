# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FormTemplates.Split do
  @moduledoc """
  A form at the start and what it makes beside it: an email and its preview, a discount and what a customer
  pays, a rate and what a parcel costs. On a page each group is a card. On a phone, or in a narrow window, the preview comes under the form.

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Split
      end

  The preview is the form's `:body` slot, given the form as it is while it is filled in:

      <.live_component module={MishkaGervaz.Form.Web.Live} id="mail" resource={MailText} ...>
        <:body :let={%{state: %{form: form}}}>
          <.mail subject={form[:subject].value} text={form[:text].value} />
        </:body>
      </.live_component>

  It is drawn again on each change. Nothing in it is posted. With no slot the form takes the whole width.
  """

  use MishkaGervaz.Form.Behaviours.Template
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.FormTemplates.{Cards, Gates}

  @impl true
  def name, do: :commerce_split

  @impl true
  def label, do: gettext("With a preview")

  @impl true
  def icon, do: "eye"

  @impl true
  def render(%{state: %{loading: :denied}} = assigns), do: Gates.standard(assigns)

  def render(assigns) do
    assigns =
      assign(assigns,
        alone: assign(assigns, :body, []),
        beside: assigns[:body] || [],
        given: Map.take(assigns, [:static, :state, :myself])
      )

    ~H"""
    <div data-role="commerce-form-split" class="@container">
      <div class={[
        "grid grid-cols-1 items-start gap-5",
        @beside != [] && "@min-[720px]:grid-cols-[minmax(0,1.5fr)_minmax(0,1fr)]"
      ]}>
        <div class={["min-w-0", Cards.chrome()]}>{Gates.standard(@alone)}</div>
        <aside
          :if={@beside != [] and @state.form}
          aria-label={gettext("Preview")}
          class="min-w-0 rounded-[16px] border border-[#ecebe6] bg-white p-5 @min-[720px]:sticky @min-[720px]:top-4"
        >
          {render_slot(@beside, @given)}
        </aside>
      </div>
    </div>
    """
  end
end
