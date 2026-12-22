# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Samples.FormsPage do
  @moduledoc "The forms' half of the sample page: each form template and field type, on one page."

  use Phoenix.LiveView

  alias MishkaCmsCoreWeb.Live.Admin.{Ask, Windows}
  alias MishkaCommerce.Samples
  alias MishkaCommerceWeb.FormTemplates.Cards
  alias MishkaCommerceWeb.Pieces
  alias MishkaCommerceWeb.Shared.{FormWindow, IoForm}
  alias MishkaCommerceWeb.UIAdapter

  @impl true
  def mount(params, _session, socket) do
    new_socket =
      socket
      |> Windows.attach()
      |> FormWindow.attach()
      |> assign(show: params["show"], ids: Map.new(params), heard: nil)

    {:ok, new_socket}
  end

  @impl true
  def handle_info({:form_saved, mode, record}, socket),
    do: {:noreply, assign(socket, :heard, {mode, record})}

  def handle_info(_message, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <Pieces.shell half="forms" user={@current_user} nonce={assigns[:csp_nonce]}>
      <div class="grid gap-6" data-heard={inspect(@heard)}>
        <.live_component
          :if={@show in [nil, "rate"]}
          module={MishkaGervaz.Form.Web.Live}
          id="sample-rate"
          resource={Samples.Rate}
          current_user={@current_user}
          defaults={%{currency: @ids["currency"] || "USD"}}
          record_id={@ids["rate"]}
        >
          <:body :let={%{state: %{form: form}}}>
            <p data-role="sample-preview">{form[:name].value}</p>
          </:body>
        </.live_component>

        <Cards.card
          :for={group <- [:checkout, :returns]}
          :if={@show in [nil, "policy"]}
          id="sample-policy"
          group={group}
          resource={Samples.Policy}
          current_user={@current_user}
          record_id={@ids["policy"]}
        />

        <.live_component
          :if={@show in [nil, "order"]}
          module={MishkaGervaz.Form.Web.Live}
          id="sample-order"
          resource={Samples.Order}
          current_user={@current_user}
          record_id={@ids["order"]}
        />

        <.live_component
          :if={@show in [nil, "connection"]}
          module={MishkaGervaz.Form.Web.Live}
          id="sample-connection"
          resource={Samples.Connection}
          current_user={@current_user}
          record_id={@ids["connection"]}
        />

        <.live_component
          :if={@show in [nil, "rule"]}
          module={MishkaGervaz.Form.Web.Live}
          id="sample-rule"
          resource={Samples.Rule}
          current_user={@current_user}
          record_id={@ids["rule"]}
        />

        <div class="flex gap-3">
          <UIAdapter.button
            look={:plain}
            label="Refund"
            phx-click={FormWindow.open("sample-refund")}
            data-testid="sample-refund-open"
          />
          <UIAdapter.button
            look={:plain}
            label="Import / Export"
            phx-click={IoForm.open("samples")}
            data-testid="sample-io-open"
          />
        </div>
        <.live_component
          module={FormWindow}
          id="sample-refund"
          resource={Samples.Refund}
          current_user={@current_user}
          title="Refund this order?"
          sub="The money goes back the way it came."
          tone={:danger}
          save="Refund"
        />
        <IoForm.window
          what="samples"
          title="Import and export samples"
          current_user={@current_user}
          columns={[{"Number", "number"}, {"Total", "total"}]}
          counts={%{all: 40, shown: 12, ticked: 0}}
        />
        <Ask.window question={@question} />
      </div>
    </Pieces.shell>
    """
  end
end
